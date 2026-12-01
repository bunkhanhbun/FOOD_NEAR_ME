import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/location_utils.dart';
import '../../domain/entities/restaurant.dart';
import '../providers/clock_provider.dart';
import '../providers/location_provider.dart';
import '../providers/map_provider.dart';
import '../providers/restaurant_provider.dart';

Color _categoryColor(String category) {
  switch (category) {
    case 'com':
      return AppColors.comCategory;
    case 'bun':
      return AppColors.bunCategory;
    case 'trasua':
      return AppColors.traSuaCategory;
    case 'anvat':
      return AppColors.anVatCategory;
    default:
      return AppColors.primary;
  }
}

String _categoryEmoji(String category) {
  switch (category) {
    case 'com':
      return '🍚';
    case 'bun':
      return '🍜';
    case 'trasua':
      return '🧋';
    case 'anvat':
      return '🍢';
    default:
      return '🍽️';
  }
}

class HomeMap extends ConsumerStatefulWidget {
  final bool isExpanded;

  const HomeMap({super.key, this.isExpanded = false});

  @override
  ConsumerState<HomeMap> createState() => _HomeMapState();
}

class _HomeMapState extends ConsumerState<HomeMap>
    with TickerProviderStateMixin {
  final _map = MapController();

  late final AnimationController _cameraAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  late final AnimationController _routeAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  VoidCallback? _cameraListener;

  LatLng? _center;
  double _zoom = 15;
  bool _mapReady = false;

  @override
  void dispose() {
    _cameraAnim.dispose();
    _routeAnim.dispose();
    super.dispose();
  }

  // Camera lướt mượt từ vị trí hiện tại tới đích
  void _flyTo(LatLng dest, {double? zoom, Duration? duration}) {
    if (!_mapReady) return;
    _cameraAnim.duration = duration ?? const Duration(milliseconds: 750);

    final from = _center ?? dest;
    final fromZoom = _zoom;
    final toZoom = zoom ?? _zoom;
    final curved = CurvedAnimation(
      parent: _cameraAnim,
      curve: Curves.easeInOutCubic,
    );

    if (_cameraListener != null) _cameraAnim.removeListener(_cameraListener!);
    _cameraListener = () {
      final t = curved.value;
      final point = LatLng(
        from.latitude + (dest.latitude - from.latitude) * t,
        from.longitude + (dest.longitude - from.longitude) * t,
      );
      final z = fromZoom + (toZoom - fromZoom) * t;
      _center = point;
      _zoom = z;
      _map.move(point, z);
    };
    _cameraAnim.addListener(_cameraListener!);
    _cameraAnim.forward(from: 0);
  }

  // Zoom vừa đủ để thấy cả người dùng và quán
  double _zoomFor(double km) {
    if (km < 0.3) return 17;
    if (km < 0.7) return 16;
    if (km < 1.4) return 15;
    if (km < 2.8) return 14;
    if (km < 5.5) return 13;
    if (km < 11) return 12;
    return 11;
  }

  void _onPinTap(Restaurant r, LocationState loc) {
    final notifier = ref.read(mapProvider.notifier);
    notifier.selectRestaurant(r);
    notifier.getRoute(
      fromLat: loc.lat!,
      fromLng: loc.lng!,
      toLat: r.lat,
      toLng: r.lng,
    );
    final km =
    LocationUtils.calculateDistance(loc.lat!, loc.lng!, r.lat, r.lng);
    _flyTo(
      LatLng((loc.lat! + r.lat) / 2, (loc.lng! + r.lng) / 2),
      zoom: _zoomFor(km),
    );
  }

  Widget _buildRoute(MapState s) {
    final all = s.routePoints;
    if (all.length < 2) return const SizedBox.shrink();
    // Vẽ dần từng đoạn theo thời gian
    final count =
    (all.length * _routeAnim.value).ceil().clamp(2, all.length).toInt();
    return PolylineLayer(
      polylines: [
        Polyline(
          points: all.sublist(0, count),
          strokeWidth: 6,
          color: AppColors.mapRoute,
          borderStrokeWidth: 2,
          borderColor: Colors.white,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Mỗi phút rebuild 1 lần để ghim/thẻ quán đổi trạng thái Mở <-> Đóng đúng giờ
    ref.watch(liveClockProvider);
    final location = ref.watch(locationProvider);
    final mapState = ref.watch(mapProvider);
    final nearby = ref.watch(nearbyRestaurantsProvider).valueOrNull ??
        const <Restaurant>[];

    // Có đường đi mới -> chạy hiệu ứng vẽ đường
    ref.listen<MapState>(mapProvider, (prev, next) {
      if (next.routePoints.isNotEmpty &&
          !identical(prev?.routePoints, next.routePoints)) {
        _routeAnim.forward(from: 0);
      }
    });

    // Đổi vị trí (GPS hoặc địa chỉ đã lưu) -> camera lướt tới đó
    ref.listen<LocationState>(locationProvider, (prev, next) {
      final moved = next.hasLocation &&
          (prev?.lat != next.lat || prev?.lng != next.lng);
      if (moved && _mapReady) {
        ref.read(mapProvider.notifier).clearSelection();
        _flyTo(LatLng(next.lat!, next.lng!), zoom: 15);
      }
    });

    if (!location.hasLocation) return const _MapLoading();

    final me = LatLng(location.lat!, location.lng!);
    final selected = mapState.selectedRestaurant;

    // Quán đang chọn vẽ sau cùng để nằm trên các ghim khác
    final ordered = [
      ...nearby.where((r) => r.id != selected?.id),
      ...nearby.where((r) => r.id == selected?.id),
    ];

    return Stack(
      children: [
        FlutterMap(
          mapController: _map,
          options: MapOptions(
            initialCenter: _center ?? me,
            initialZoom: _zoom,
            minZoom: 4,
            maxZoom: 18,
            onMapReady: () {
              _mapReady = true;
              _center ??= me;
            },
            onPositionChanged: (position, hasGesture) {
              if (position.center != null) _center = position.center;
              if (position.zoom != null) _zoom = position.zoom!;
            },
            onTap: (_, __) => ref.read(mapProvider.notifier).clearSelection(),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.foodnearme.app',
            ),
            AnimatedBuilder(
              animation: _routeAnim,
              builder: (_, __) => _buildRoute(mapState),
            ),
            MarkerLayer(
              markers: [
                for (var i = 0; i < ordered.length; i++)
                  Marker(
                    point: LatLng(ordered[i].lat, ordered[i].lng),
                    width: 64,
                    height: 64,
                    child: _RestaurantPin(
                      key: ValueKey(ordered[i].id),
                      restaurant: ordered[i],
                      index: i,
                      selected: ordered[i].id == selected?.id,
                      onTap: () => _onPinTap(ordered[i], location),
                    ),
                  ),
                Marker(
                  point: me,
                  width: 80,
                  height: 80,
                  child: const _PulsingUserDot(),
                ),
              ],
            ),
          ],
        ),

        // Ghi nguồn bản đồ theo giấy phép OpenStreetMap
        const Positioned(
          left: 8,
          bottom: 4,
          child: Text(
            '© OpenStreetMap',
            style: TextStyle(fontSize: 9, color: Colors.black54),
          ),
        ),

        // Nút điều khiển bản đồ (nút phóng to/thu nhỏ nằm ngay trên dấu '+')
        Positioned(
          right: 12,
          bottom: 12,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _MapButton(
                icon: widget.isExpanded
                    ? Icons.fullscreen_exit_rounded
                    : Icons.fullscreen_rounded,
                onTap: () {
                  if (widget.isExpanded) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const _ExpandedMapScreen(),
                      ),
                    );
                  }
                },
              ),
              const SizedBox(height: 8),
              _MapButton(
                icon: Icons.add_rounded,
                onTap: () => _flyTo(
                  _center ?? me,
                  zoom: math.min(18.0, _zoom + 1),
                  duration: const Duration(milliseconds: 300),
                ),
              ),
              const SizedBox(height: 8),
              _MapButton(
                icon: Icons.remove_rounded,
                onTap: () => _flyTo(
                  _center ?? me,
                  zoom: math.max(4.0, _zoom - 1),
                  duration: const Duration(milliseconds: 300),
                ),
              ),
              const SizedBox(height: 8),
              _MapButton(
                icon: Icons.my_location_rounded,
                color: AppColors.primary,
                onTap: () {
                  ref.read(locationProvider.notifier).getCurrentLocation();
                  ref.read(mapProvider.notifier).clearSelection();
                  _flyTo(me, zoom: 16);
                },
              ),
            ],
          ),
        ),

        // Thẻ quán đang chọn trượt lên từ dưới
        Positioned(
          left: 12,
          right: 64,
          bottom: 12,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.4),
                  end: Offset.zero,
                ).animate(anim),
                child: child,
              ),
            ),
            child: selected == null
                ? const SizedBox.shrink(key: ValueKey('none'))
                : _SelectedCard(
              key: ValueKey(selected.id),
              restaurant: selected,
              mapState: mapState,
            ),
          ),
        ),
      ],
    );
  }
}

class _ExpandedMapScreen extends StatelessWidget {
  const _ExpandedMapScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: HomeMap(isExpanded: true),
      ),
    );
  }
}

// ── Chấm vị trí người dùng có vòng lan tỏa ─────────────────

class _PulsingUserDot extends StatefulWidget {
  const _PulsingUserDot();

  @override
  State<_PulsingUserDot> createState() => _PulsingUserDotState();
}

class _PulsingUserDotState extends State<_PulsingUserDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final t = _c.value;
        final size = 80 * (0.3 + 0.7 * t);
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withOpacity(0.35 * (1 - t)),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 3),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.5),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// ── Ghim quán ──────────────────────────────────────────────

class _RestaurantPin extends StatelessWidget {
  final Restaurant restaurant;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  const _RestaurantPin({
    super.key,
    required this.restaurant,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color =
    restaurant.isOpen ? _categoryColor(restaurant.category) : Colors.grey;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + math.min(index, 8) * 60),
        curve: Curves.easeOutBack,
        builder: (_, value, child) =>
            Transform.scale(scale: value, child: child),
        child: AnimatedScale(
          scale: selected ? 1.3 : 1.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.5),
                      blurRadius: selected ? 12 : 6,
                      spreadRadius: selected ? 2 : 0,
                    ),
                  ],
                ),
                child: Text(
                  _categoryEmoji(restaurant.category),
                  style: const TextStyle(fontSize: 18),
                ),
              ),
              if (selected)
                Positioned(
                  top: 54,
                  left: -40,
                  right: -40,
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 120),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 4),
                        ],
                      ),
                      child: Text(
                        restaurant.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Thẻ thông tin quán đang chọn ───────────────────────────

class _SelectedCard extends StatelessWidget {
  final Restaurant restaurant;
  final MapState mapState;

  const _SelectedCard({
    super.key,
    required this.restaurant,
    required this.mapState,
  });

  Widget _info() {
    if (mapState.isLoadingRoute) {
      return const Row(
        children: [
          SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
          SizedBox(width: 6),
          Text(
            'Đang tìm đường...',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      );
    }
    final km = mapState.routeDistanceKm ?? restaurant.distanceKm;
    final minutes = mapState.routeMinutes;
    final parts = <String>[];
    if (km != null) parts.add(LocationUtils.formatDistance(km));
    if (minutes != null) parts.add('~$minutes phút');
    return Text(
      parts.isEmpty ? '' : '🏍 ${parts.join(' · ')}',
      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color =
    restaurant.isOpen ? _categoryColor(restaurant.category) : Colors.grey;

    return GestureDetector(
      onTap: () => context.push('/restaurant/${restaurant.id}'),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _categoryEmoji(restaurant.category),
                style: const TextStyle(fontSize: 22),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    restaurant.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    restaurant.isOpen ? '● Đang mở' : '● Đã đóng',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: restaurant.isOpen
                          ? AppColors.success
                          : AppColors.error,
                    ),
                  ),
                  const SizedBox(height: 2),
                  _info(),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: () => context.push('/restaurant/${restaurant.id}'),
              style: ElevatedButton.styleFrom(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                minimumSize: Size.zero,
              ),
              child: const Text('Xem', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Nút tròn trên bản đồ ───────────────────────────────────

class _MapButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  const _MapButton({
    required this.icon,
    required this.onTap,
    this.color = AppColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 3,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, color: color, size: 22),
        ),
      ),
    );
  }
}

class _MapLoading extends StatelessWidget {
  const _MapLoading();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceVariant,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: AppColors.primary),
          SizedBox(height: 12),
          Text(
            'Đang xác định vị trí của bạn...',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}