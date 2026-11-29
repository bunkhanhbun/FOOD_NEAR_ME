import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/location_utils.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/map_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/restaurant_card.dart';
import '../../widgets/flash_sale_card.dart';
import '../../widgets/category_filter.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _mapController = MapController();
  final _searchCtrl    = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final location   = ref.watch(locationProvider);
    final mapState   = ref.watch(mapProvider);
    final user       = ref.watch(currentUserProvider).valueOrNull;
    final nearby     = ref.watch(nearbyRestaurantsProvider);
    final trending   = ref.watch(trendingRestaurantsProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/chat'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.smart_toy_rounded),
        label: const Text('Hỏi trợ lý'),
      ),
      body: Column(
        children: [
          // ── TOP HALF: Map ─────────────────────
          Expanded(
            flex: 1,
            child: Stack(
              children: [
                // Map
                location.hasLocation
                    ? FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: LatLng(
                        location.lat!, location.lng!),
                    initialZoom: 15,
                    onTap: (_, __) =>
                        ref.read(mapProvider.notifier)
                            .clearSelection(),
                  ),
                  children: [
                    // OSM Tile Layer
                    TileLayer(
                      urlTemplate:
                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName:
                      'com.foodnearme.app',
                    ),

                    // Route Polyline
                    if (mapState.routePoints.isNotEmpty)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: mapState.routePoints,
                            color: AppColors.mapRoute,
                            strokeWidth: 4,
                          ),
                        ],
                      ),

                    // Markers
                    MarkerLayer(
                      markers: [
                        // User location
                        Marker(
                          point: LatLng(
                              location.lat!, location.lng!),
                          width: 40,
                          height: 40,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: Colors.white,
                                  width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary
                                      .withOpacity(0.4),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.person_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),

                        // Restaurant markers
                        ...nearby.valueOrNull
                            ?.map((r) => Marker(
                          point:
                          LatLng(r.lat, r.lng),
                          width: 36,
                          height: 36,
                          child: GestureDetector(
                            onTap: () {
                              ref
                                  .read(mapProvider
                                  .notifier)
                                  .selectRestaurant(
                                  r);
                              ref
                                  .read(mapProvider
                                  .notifier)
                                  .getRoute(
                                fromLat:
                                location.lat!,
                                fromLng:
                                location.lng!,
                                toLat: r.lat,
                                toLng: r.lng,
                              );
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: r.isOpen
                                    ? AppColors
                                    .mapMarkerOpen
                                    : AppColors.error,
                                shape:
                                BoxShape.circle,
                                border: Border.all(
                                    color: Colors.white,
                                    width: 2),
                              ),
                              child: const Icon(
                                Icons
                                    .restaurant_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ))
                            .toList() ??
                            [],
                      ],
                    ),
                  ],
                )
                    : Container(
                  color: AppColors.surfaceVariant,
                  child: const Center(
                    child: CircularProgressIndicator(
                        color: AppColors.primary),
                  ),
                ),

                // ── Search Bar overlay ────────
                Positioned(
                  top: MediaQuery.of(context).padding.top + 12,
                  left: 16,
                  right: 16,
                  child: _SearchBar(
                    controller: _searchCtrl,
                    location: location,
                    user: user,
                  ),
                ),

                // ── GPS Button ────────────────
                Positioned(
                  bottom: 16,
                  right: 16,
                  child: FloatingActionButton.small(
                    backgroundColor: AppColors.surface,
                    onPressed: () async {
                      await ref
                          .read(locationProvider.notifier)
                          .getCurrentLocation();
                      if (location.hasLocation) {
                        _mapController.move(
                          LatLng(location.lat!, location.lng!),
                          15,
                        );
                      }
                    },
                    child: const Icon(Icons.my_location_rounded,
                        color: AppColors.primary),
                  ),
                ),

                // ── Selected Restaurant Card ──
                if (mapState.selectedRestaurant != null)
                  Positioned(
                    bottom: 16,
                    left: 16,
                    right: 60,
                    child: _SelectedRestaurantCard(
                      restaurant: mapState.selectedRestaurant!,
                      location: location,
                    ),
                  ),
              ],
            ),
          ),

          // ── BOTTOM HALF: Discovery ────────────
          Expanded(
            flex: 1,
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius:
                BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(top: 8, bottom: 80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(top: 8, bottom: 16),
                        decoration: BoxDecoration(
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),

                    // Category Filter
                    const CategoryFilter(),
                    const SizedBox(height: 20),

                    // Section 0: Dành riêng cho bạn
                    const _SectionHeader(title: '✨ Dành riêng cho bạn'),
                    const SizedBox(height: 12),
                    ref.watch(recommendationsProvider).when(
                      data: (restaurants) => restaurants.isEmpty
                          ? const SizedBox()
                          : SizedBox(
                        height: 232,
                        child: ListView.separated(
                          padding:
                          const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: restaurants.length,
                          separatorBuilder: (_, __) =>
                          const SizedBox(width: 12),
                          itemBuilder: (_, i) => SizedBox(
                            width: 200,
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                RestaurantCard(
                                    restaurant: restaurants[i]),
                                const SizedBox(height: 6),
                                Text(
                                  _reasonText(restaurants[i].reasons),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                              .animate(delay: (i * 60).ms)
                              .fadeIn()
                              .slideX(begin: 0.2),
                        ),
                      ),
                      loading: () => const SizedBox(
                          height: 120,
                          child: Center(
                              child: CircularProgressIndicator())),
                      error: (_, __) => const SizedBox(),
                    ),

                    const SizedBox(height: 20),

                    // Section 1: Gần nhất
                    _SectionHeader(
                      title: AppStrings.nearbyRestaurants,
                      onSeeAll: () => context.push('/search'),
                    ),
                    const SizedBox(height: 12),
                    nearby.when(
                      data: (restaurants) => restaurants.isEmpty
                          ? _EmptySection(
                          message: AppStrings.errorNoNearby)
                          : SizedBox(
                        height: 200,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: restaurants.length,
                          separatorBuilder: (_, __) =>
                          const SizedBox(width: 12),
                          itemBuilder: (_, i) =>
                              RestaurantCard(
                                restaurant: restaurants[i],
                              ).animate(
                                  delay: (i * 60).ms)
                                  .fadeIn()
                                  .slideX(begin: 0.2),
                        ),
                      ),
                      loading: () => const Center(
                          child: CircularProgressIndicator()),
                      error: (e, _) => _EmptySection(message: '$e'),
                    ),

                    const SizedBox(height: 20),

                    // Section 2: Trending
                    _SectionHeader(
                      title: AppStrings.trending,
                      onSeeAll: () => context.push('/search'),
                    ),
                    const SizedBox(height: 12),
                    trending.when(
                      data: (restaurants) => restaurants.isEmpty
                          ? _EmptySection(
                          message: 'Chưa có dữ liệu')
                          : SizedBox(
                        height: 200,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: restaurants.length,
                          separatorBuilder: (_, __) =>
                          const SizedBox(width: 12),
                          itemBuilder: (_, i) =>
                              RestaurantCard(
                                restaurant: restaurants[i],
                                showTrending: true,
                              ),
                        ),
                      ),
                      loading: () => const Center(
                          child: CircularProgressIndicator()),
                      error: (_, __) => const SizedBox(),
                    ),

                    const SizedBox(height: 20),

                    // Section 3: Flash Sale
                    _SectionHeader(
                      title: AppStrings.flashSale,
                      onSeeAll: null,
                    ),
                    const SizedBox(height: 12),

                    ref.watch(flashSaleWithRestaurantProvider).when(
                      data: (items) => items.isEmpty
                          ? const _EmptySection(
                        message: 'Không có ưu đãi hiện tại',
                      )
                          : SizedBox(
                        height: 220,
                        child: ListView.separated(
                          padding:
                          const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                          const SizedBox(width: 12),
                          itemBuilder: (_, i) => FlashSaleCard(
                            dish: items[i].dish,
                            restaurantId: items[i].restaurantId,
                            restaurantName: items[i].restaurantName,
                          ),
                        ),
                      ),
                      loading: () => const SizedBox(),
                      error: (_, __) => const SizedBox(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Search Bar Widget ──────────────────────────

class _SearchBar extends ConsumerWidget {
  final TextEditingController controller;
  final LocationState location;
  final dynamic user;

  const _SearchBar({
    required this.controller,
    required this.location,
    required this.user,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        // Location selector
        GestureDetector(
          onTap: () => _showLocationPicker(context, ref),
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.location_on_rounded,
                    color: AppColors.primary, size: 16),
                const SizedBox(width: 4),
                Text(
                  location.address ?? 'Đang lấy vị trí...',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Icon(Icons.keyboard_arrow_down_rounded,
                    size: 16, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),

        // Search field
        GestureDetector(
          onTap: () => context.push('/search'),
          child: Container(
            padding: const EdgeInsets.symmetric(
                horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Row(
              children: [
                Icon(Icons.search_rounded,
                    color: AppColors.textHint),
                SizedBox(width: 10),
                Text(
                  AppStrings.searchHint,
                  style: TextStyle(
                      color: AppColors.textHint, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showLocationPicker(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _LocationPickerSheet(user: user),
    );
  }
}

class _LocationPickerSheet extends ConsumerWidget {
  final dynamic user;
  const _LocationPickerSheet({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Chọn vị trí',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),

          // GPS
          ListTile(
            leading: const Icon(Icons.my_location_rounded,
                color: AppColors.primary),
            title: const Text('Vị trí hiện tại'),
            onTap: () async {
              Navigator.pop(context);
              await ref
                  .read(locationProvider.notifier)
                  .getCurrentLocation();
            },
          ),

          // Saved addresses
          if (user?.savedAddresses.isNotEmpty ?? false) ...[
            const Divider(),
            ...user.savedAddresses.map((addr) => ListTile(
              leading: Icon(
                addr.label == 'Nhà riêng'
                    ? Icons.home_rounded
                    : Icons.work_rounded,
                color: AppColors.secondary,
              ),
              title: Text(addr.label),
              subtitle: Text(addr.address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              onTap: () {
                Navigator.pop(context);
                ref
                    .read(locationProvider.notifier)
                    .setSavedAddress(addr);
              },
            )),
          ],
        ],
      ),
    );
  }
}

class _SelectedRestaurantCard extends ConsumerWidget {
  final Restaurant restaurant;
  final LocationState location;
  const _SelectedRestaurantCard(
      {required this.restaurant, required this.location});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.surfaceVariant,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.restaurant_rounded,
                color: AppColors.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(restaurant.name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                Text(
                  restaurant.distanceKm != null
                      ? LocationUtils.formatDistance(
                      restaurant.distanceKm!)
                      : '',
                  style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () =>
                context.push('/restaurant/${restaurant.id}'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
            ),
            child: const Text('Xem', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

// ── Helper Widgets ─────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const _SectionHeader({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700)),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: Text(AppStrings.seeAll,
                  style:
                  const TextStyle(color: AppColors.primary)),
            ),
        ],
      ),
    );
  }
}

class _EmptySection extends StatelessWidget {
  final String message;
  const _EmptySection({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Text(message,
          style: const TextStyle(color: AppColors.textSecondary)),
    );
  }
}

String _reasonText(List<String> reasons) {
  const categoryNames = {
    'com': 'Cơm',
    'bun': 'Bún/Phở',
    'trasua': 'Trà sữa',
    'anvat': 'Ăn vặt',
  };
  for (final r in reasons) {
    if (r.startsWith('category:')) {
      final c = r.substring(9);
      return 'Vì bạn hay xem ${categoryNames[c] ?? c}';
    }
  }
  for (final r in reasons) {
    if (r.startsWith('hashtag:')) {
      return 'Giống ${r.substring(8)} bạn từng xem';
    }
  }
  if (reasons.contains('near')) return 'Rất gần bạn';
  if (reasons.contains('popular')) return 'Được nhiều người xem';
  if (reasons.contains('top_rated')) return 'Đánh giá cao';
  return 'Gợi ý cho bạn';
}