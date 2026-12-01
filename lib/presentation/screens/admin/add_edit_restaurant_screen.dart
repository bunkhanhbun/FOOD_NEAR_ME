import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/opening_hours_utils.dart';
import '../../../data/models/restaurant_model.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/auth_provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/restaurant_provider.dart';
import 'package:food_near_me/presentation/providers/location_provider.dart';

class AddEditRestaurantScreen extends ConsumerStatefulWidget {
  final String? restaurantId;
  const AddEditRestaurantScreen({super.key, this.restaurantId});

  @override
  ConsumerState<AddEditRestaurantScreen> createState() =>
      _AddEditRestaurantScreenState();
}

class _AddEditRestaurantScreenState
    extends ConsumerState<AddEditRestaurantScreen> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _picker = ImagePicker();
  final _inlineMapCtrl = MapController();

  XFile? _selectedImage;
  String? _imageUrl;
  String _category = 'com';
  double? _lat;
  double? _lng;
  double _inlineZoom = 16;

  final List<String> _hashtags = [];
  final _hashtagCtrl = TextEditingController();

  // Mặc định 08:00 - 22:00
  int _openMinutes = 8 * 60;
  int _closeMinutes = 22 * 60;
  bool _overnight = false;

  bool _loading = false;
  bool _initialLoading = false;
  Restaurant? _editingRestaurant;

  final _categories = const [
    ('com', '🍚 Cơm'),
    ('bun', '🍜 Bún/Phở'),
    ('trasua', '🧋 Trà sữa'),
    ('anvat', '🍢 Ăn vặt'),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.restaurantId != null) {
      Future.microtask(_loadRestaurantForEdit);
    }
  }

  Future<void> _loadRestaurantForEdit() async {
    setState(() => _initialLoading = true);
    try {
      final restaurant = await ref
          .read(restaurantRepositoryProvider)
          .getRestaurantById(widget.restaurantId!);

      if (!mounted || restaurant == null) return;

      _editingRestaurant = restaurant;
      _nameCtrl.text = restaurant.name;
      _addressCtrl.text = restaurant.address;
      _phoneCtrl.text = restaurant.phone ?? '';
      _descCtrl.text = restaurant.description ?? '';
      _imageUrl = restaurant.imageUrl;
      _category = restaurant.category;
      _lat = restaurant.lat;
      _lng = restaurant.lng;

      final parsed = OpeningHoursUtils.parse(restaurant.openingHours);
      if (parsed != null) {
        _openMinutes = parsed.startMinutes.clamp(0, 1425);
        _closeMinutes = parsed.endMinutes.clamp(0, 1440);
        _overnight = _closeMinutes < _openMinutes;
      }

      _hashtags
        ..clear()
        ..addAll(restaurant.hashtags);

      setState(() {});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không tải được thông tin quán: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _initialLoading = false);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _phoneCtrl.dispose();
    _hashtagCtrl.dispose();
    _descCtrl.dispose();
    _inlineMapCtrl.dispose();
    super.dispose();
  }

  String get _formattedOpeningHours => OpeningHoursRange(
    startMinutes: _openMinutes,
    endMinutes: _closeMinutes,
  ).formatted;

  bool _isOpenAt(DateTime now) => OpeningHoursRange(
    startMinutes: _openMinutes,
    endMinutes: _closeMinutes,
  ).isOpenAt(now);

  void _setPickedLocation(LatLng point, {String? suggestedAddress}) {
    setState(() {
      _lat = point.latitude;
      _lng = point.longitude;
      if (suggestedAddress != null &&
          suggestedAddress.trim().isNotEmpty &&
          _addressCtrl.text.trim().isEmpty) {
        _addressCtrl.text = suggestedAddress.trim();
      }
    });
    try {
      _inlineMapCtrl.move(point, _inlineZoom);
    } catch (_) {}
  }

  Future<void> _openFullLocationPicker(LatLng fallbackCenter) async {
    final result = await Navigator.of(context).push<_PickedLocationResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullScreenLocationPicker(
          initialCenter: (_lat != null && _lng != null)
              ? LatLng(_lat!, _lng!)
              : fallbackCenter,
          initialAddress: _addressCtrl.text.trim(),
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _lat = result.point.latitude;
      _lng = result.point.longitude;
      if (result.address != null && result.address!.trim().isNotEmpty) {
        _addressCtrl.text = result.address!.trim();
      }
    });
    try {
      _inlineMapCtrl.move(result.point, 17);
      _inlineZoom = 17;
    } catch (_) {}
  }

  Future<void> _pickExactTime({required bool isStart}) async {
    final initial = OpeningHoursUtils.minutesToTimeOfDay(
      isStart ? _openMinutes : (_closeMinutes == 1440 ? 0 : _closeMinutes),
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: isStart ? 'Chọn giờ mở cửa' : 'Chọn giờ đóng cửa',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;

    final mins = OpeningHoursUtils.timeOfDayToMinutes(picked);
    setState(() {
      if (isStart) {
        _openMinutes = mins;
        if (!_overnight && _closeMinutes <= _openMinutes) {
          _closeMinutes = (_openMinutes + 60).clamp(15, 1440);
        }
      } else {
        _closeMinutes = mins == 0 && !_overnight ? 1440 : mins;
        if (!_overnight && _closeMinutes <= _openMinutes) {
          _overnight = true;
        } else if (_overnight && _closeMinutes > _openMinutes) {
          _overnight = false;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.restaurantId != null;
    final location = ref.watch(locationProvider);
    final now = ref.watch(liveClockProvider).valueOrNull ?? DateTime.now();
    final liveIsOpen = _isOpenAt(now);

    final defaultCenter = LatLng(
      _lat ?? location.lat ?? 15.9750,
      _lng ?? location.lng ?? 108.2530,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
            isEdit ? AppStrings.editRestaurant : AppStrings.addRestaurant),
      ),
      body: _initialLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                  labelText: 'Tên quán',
                  prefixIcon: Icon(Icons.restaurant_rounded)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _addressCtrl,
              decoration: InputDecoration(
                labelText: 'Địa chỉ',
                prefixIcon: const Icon(Icons.location_on_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Tìm tọa độ từ địa chỉ này',
                  icon: const Icon(Icons.search_rounded,
                      color: AppColors.primary),
                  onPressed: () =>
                      _openFullLocationPicker(defaultCenter),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                  labelText: 'Số điện thoại',
                  prefixIcon: Icon(Icons.phone_rounded)),
            ),
            const SizedBox(height: 12),
            _RestaurantImagePicker(
              imageUrl: _imageUrl,
              selectedImage: _selectedImage,
              onPick: _pickRestaurantImage,
              onRemove: () {
                setState(() {
                  _selectedImage = null;
                  _imageUrl = null;
                });
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mô tả quán',
                prefixIcon: Icon(Icons.description_outlined),
                hintText: 'Giới thiệu về quán...',
              ),
            ),
            const SizedBox(height: 16),

            // ── Bộ chọn giờ mở cửa dạng kéo thả + cập nhật thời gian thực ──
            _OpeningHoursSliderCard(
              openMinutes: _openMinutes,
              closeMinutes: _closeMinutes,
              overnight: _overnight,
              liveIsOpen: liveIsOpen,
              now: now,
              onRangeChanged: (start, end) {
                setState(() {
                  _openMinutes = start;
                  _closeMinutes = end;
                });
              },
              onOvernightChanged: (value) {
                setState(() {
                  _overnight = value;
                  if (_overnight && _closeMinutes >= _openMinutes) {
                    _closeMinutes = 2 * 60;
                  } else if (!_overnight &&
                      _closeMinutes <= _openMinutes) {
                    _closeMinutes =
                        (_openMinutes + 4 * 60).clamp(60, 1440);
                  }
                });
              },
              onTapOpenTime: () => _pickExactTime(isStart: true),
              onTapCloseTime: () => _pickExactTime(isStart: false),
              onPresetSelected: (start, end, overnight) {
                setState(() {
                  _openMinutes = start;
                  _closeMinutes = end;
                  _overnight = overnight;
                });
              },
            ),

            const SizedBox(height: 16),
            const Text('Danh mục',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: _categories.map((c) {
                final (value, label) = c;
                final selected = _category == value;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => setState(() => _category = value),
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                      color: selected
                          ? Colors.white
                          : AppColors.textPrimary),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            const Text('Hashtags',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hashtagCtrl,
                    decoration: const InputDecoration(
                        hintText: 'Thêm hashtag (vd: ngon, rẻ)'),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final tag = _hashtagCtrl.text.trim();
                    if (tag.isNotEmpty) {
                      setState(() {
                        _hashtags
                            .add(tag.startsWith('#') ? tag : '#$tag');
                        _hashtagCtrl.clear();
                      });
                    }
                  },
                  child: const Text('Thêm'),
                ),
              ],
            ),
            if (_hashtags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: _hashtags
                    .map((tag) => Chip(
                  label: Text(tag),
                  onDeleted: () =>
                      setState(() => _hashtags.remove(tag)),
                ))
                    .toList(),
              ),
            ],
            const SizedBox(height: 20),

            // ── Khu vực chọn vị trí trực quan + tìm địa chỉ + mở rộng bản đồ ──
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Vị trí quán ăn',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      _openFullLocationPicker(defaultCenter),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.open_in_full_rounded, size: 17),
                  label: const Text(
                    'Chọn toàn màn hình',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Thanh tìm nhanh địa chỉ cụ thể ngay trên form
            _InlineAddressSearchBox(
              initialQuery: _addressCtrl.text,
              onLocationPicked: (point, address) {
                _setPickedLocation(point, suggestedAddress: address);
                if (address.isNotEmpty) {
                  _addressCtrl.text = address;
                }
              },
            ),
            const SizedBox(height: 8),

            Row(
              children: [
                Expanded(
                  child: Text(
                    _lat != null && _lng != null
                        ? '✅ Đã chọn: ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}'
                        : AppStrings.tapMapToPin,
                    style: TextStyle(
                      color: _lat != null
                          ? AppColors.success
                          : AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (location.hasLocation)
                  TextButton.icon(
                    onPressed: () {
                      final me = LatLng(location.lat!, location.lng!);
                      _setPickedLocation(me);
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.secondary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.my_location_rounded, size: 15),
                    label: const Text(
                      'Vị trí của tôi',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 290,
                color: AppColors.surfaceVariant,
                child: Stack(
                  children: [
                    FlutterMap(
                      key: ValueKey(
                        'inline_${_lat?.toStringAsFixed(5)}_${_lng?.toStringAsFixed(5)}',
                      ),
                      mapController: _inlineMapCtrl,
                      options: MapOptions(
                        initialCenter: defaultCenter,
                        initialZoom: _inlineZoom,
                        onPositionChanged: (pos, _) {
                          if (pos.zoom != null) _inlineZoom = pos.zoom!;
                        },
                        onTap: (_, point) => _setPickedLocation(point),
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName: 'com.foodnearme.app',
                        ),
                        if (_lat != null && _lng != null)
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(_lat!, _lng!),
                                width: 44,
                                height: 44,
                                child: const Icon(
                                  Icons.location_pin,
                                  color: AppColors.primary,
                                  size: 44,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),

                    // Cụm nút zoom + mở rộng trên bản đồ nhỏ
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Column(
                        children: [
                          _MiniMapIconBtn(
                            icon: Icons.fullscreen_rounded,
                            tooltip: 'Phóng to bản đồ chọn vị trí',
                            onTap: () =>
                                _openFullLocationPicker(defaultCenter),
                          ),
                          const SizedBox(height: 6),
                          _MiniMapIconBtn(
                            icon: Icons.add_rounded,
                            tooltip: 'Phóng to',
                            onTap: () {
                              final target = (_lat != null && _lng != null)
                                  ? LatLng(_lat!, _lng!)
                                  : defaultCenter;
                              _inlineZoom =
                                  (_inlineZoom + 1).clamp(4.0, 18.0);
                              _inlineMapCtrl.move(target, _inlineZoom);
                            },
                          ),
                          const SizedBox(height: 6),
                          _MiniMapIconBtn(
                            icon: Icons.remove_rounded,
                            tooltip: 'Thu nhỏ',
                            onTap: () {
                              final target = (_lat != null && _lng != null)
                                  ? LatLng(_lat!, _lng!)
                                  : defaultCenter;
                              _inlineZoom =
                                  (_inlineZoom - 1).clamp(4.0, 18.0);
                              _inlineMapCtrl.move(target, _inlineZoom);
                            },
                          ),
                        ],
                      ),
                    ),

                    // Thanh gợi ý bấm mở rộng ở đáy bản đồ
                    Positioned(
                      left: 10,
                      right: 10,
                      bottom: 10,
                      child: GestureDetector(
                        onTap: () =>
                            _openFullLocationPicker(defaultCenter),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.94),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black12,
                                blurRadius: 6,
                              ),
                            ],
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.touch_app_rounded,
                                  size: 16, color: AppColors.primary),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Chạm bản đồ hoặc mở rộng để kéo ghim chính xác',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded,
                                  size: 18,
                                  color: AppColors.textSecondary),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _save,
                child: _loading
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
                    : Text(isEdit ? 'Cập nhật' : 'Thêm quán'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickRestaurantImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedImage = picked);
  }

  Future<String?> _resolveRestaurantImageUrl() async {
    if (_selectedImage == null) return _imageUrl;
    return ref.read(apiDataSourceProvider).uploadImage(
      _selectedImage!.path,
      _selectedImage!.name,
      folder: 'restaurants',
    );
  }

  Future<void> _save() async {
    if (_nameCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên quán')),
      );
      return;
    }
    if (_lat == null || _lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn vị trí trên bản đồ')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final oldRestaurant = _editingRestaurant;
      final uploadedImageUrl = await _resolveRestaurantImageUrl();
      final computedIsOpen = _isOpenAt(DateTime.now());

      final restaurant = RestaurantModel(
        id: widget.restaurantId ?? '',
        name: _nameCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        lat: _lat!,
        lng: _lng!,
        category: _category,
        rating: oldRestaurant?.rating ?? 0.0,
        viewCount: oldRestaurant?.viewCount ?? 0,
        favoriteCount: oldRestaurant?.favoriteCount ?? 0,
        isOpen: computedIsOpen,
        openingHours: _formattedOpeningHours,
        phone:
        _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
        hashtags: List<String>.from(_hashtags),
        featuredDishes: oldRestaurant?.featuredDishes ?? [],
        imageUrl: uploadedImageUrl,
        description:
        _descCtrl.text.trim().isNotEmpty ? _descCtrl.text.trim() : null,
        source: oldRestaurant?.source ?? 'manual',
        placeId: oldRestaurant?.placeId,
        distanceKm: oldRestaurant?.distanceKm,
        isFavorited: oldRestaurant?.isFavorited ?? false,
      );

      if (widget.restaurantId == null) {
        await ref
            .read(restaurantRepositoryProvider)
            .addRestaurant(restaurant);
      } else {
        await ref
            .read(restaurantRepositoryProvider)
            .updateRestaurant(restaurant);
      }

      ref.invalidate(nearbyRestaurantsProvider);
      ref.invalidate(trendingRestaurantsProvider);
      if (widget.restaurantId != null) {
        ref.invalidate(restaurantDetailProvider(widget.restaurantId!));
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Lưu thành công!'),
            backgroundColor: AppColors.success,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}

// ── Tìm kiếm địa chỉ cụ thể (Nominatim OpenStreetMap) ──────

class _NominatimPlace {
  final String displayName;
  final double lat;
  final double lng;

  const _NominatimPlace({
    required this.displayName,
    required this.lat,
    required this.lng,
  });
}

class _NominatimService {
  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 8),
    headers: {
      'User-Agent': 'FoodNearMe/1.0 (Flutter Admin Location Picker)',
      'Accept-Language': 'vi',
    },
  ));

  static Future<List<_NominatimPlace>> search(String query) async {
    final q = query.trim();
    if (q.length < 3) return const [];

    final res = await _dio.get(
      'https://nominatim.openstreetmap.org/search',
      queryParameters: {
        'q': q,
        'format': 'json',
        'limit': 5,
        'countrycodes': 'vn',
        'addressdetails': 1,
      },
    );

    final list = res.data as List? ?? const [];
    return list.map((raw) {
      final map = raw as Map;
      return _NominatimPlace(
        displayName: (map['display_name'] ?? '').toString(),
        lat: double.tryParse(map['lat'].toString()) ?? 0.0,
        lng: double.tryParse(map['lon'].toString()) ?? 0.0,
      );
    }).where((p) => p.lat != 0.0 && p.lng != 0.0).toList();
  }

  static Future<String?> reverse(LatLng point) async {
    try {
      final res = await _dio.get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'lat': point.latitude,
          'lon': point.longitude,
          'format': 'json',
        },
      );
      final data = res.data as Map?;
      return data?['display_name']?.toString();
    } catch (_) {
      return null;
    }
  }
}

class _InlineAddressSearchBox extends StatefulWidget {
  final String initialQuery;
  final void Function(LatLng point, String address) onLocationPicked;

  const _InlineAddressSearchBox({
    required this.initialQuery,
    required this.onLocationPicked,
  });

  @override
  State<_InlineAddressSearchBox> createState() =>
      _InlineAddressSearchBoxState();
}

class _InlineAddressSearchBoxState extends State<_InlineAddressSearchBox> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  bool _searching = false;
  List<_NominatimPlace> _results = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() {
        _results = const [];
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _runSearch(value));
  }

  Future<void> _runSearch(String query) async {
    setState(() => _searching = true);
    try {
      final items = await _NominatimService.search(query);
      if (!mounted) return;
      setState(() => _results = items);
    } catch (_) {
      if (!mounted) return;
      setState(() => _results = const []);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: _searchCtrl,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          onSubmitted: _runSearch,
          decoration: InputDecoration(
            hintText: 'Nhập địa chỉ cụ thể để tìm vị trí (vd: 470 Trần Đại Nghĩa)...',
            prefixIcon: const Icon(Icons.travel_explore_rounded,
                color: AppColors.primary),
            suffixIcon: _searching
                ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
                : (_searchCtrl.text.isNotEmpty
                ? IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              onPressed: () {
                _searchCtrl.clear();
                setState(() => _results = const []);
              },
            )
                : null),
          ),
        ),
        if (_results.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _results.length,
              separatorBuilder: (_, __) =>
              const Divider(height: 1, color: AppColors.divider),
              itemBuilder: (_, idx) {
                final item = _results[idx];
                return ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_rounded,
                      color: AppColors.primary, size: 20),
                  title: Text(
                    item.displayName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    setState(() {
                      _results = const [];
                      _searchCtrl.text = item.displayName;
                    });
                    widget.onLocationPicked(
                      LatLng(item.lat, item.lng),
                      item.displayName,
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }
}

// ── Màn hình chọn vị trí toàn màn hình (ghim cố định ở tâm bản đồ) ──

class _PickedLocationResult {
  final LatLng point;
  final String? address;

  const _PickedLocationResult({required this.point, this.address});
}

class _FullScreenLocationPicker extends ConsumerStatefulWidget {
  final LatLng initialCenter;
  final String initialAddress;

  const _FullScreenLocationPicker({
    required this.initialCenter,
    required this.initialAddress,
  });

  @override
  ConsumerState<_FullScreenLocationPicker> createState() =>
      _FullScreenLocationPickerState();
}

class _FullScreenLocationPickerState
    extends ConsumerState<_FullScreenLocationPicker> {
  final _mapCtrl = MapController();
  late final _searchCtrl = TextEditingController(text: widget.initialAddress);
  late LatLng _center = widget.initialCenter;
  double _zoom = 17;
  bool _searching = false;
  bool _resolvingAddress = false;
  String? _resolvedAddress;
  List<_NominatimPlace> _suggestions = const [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _resolvedAddress =
    widget.initialAddress.isNotEmpty ? widget.initialAddress : null;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _mapCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() => _suggestions = const []);
      return;
    }
    _debounce =
        Timer(const Duration(milliseconds: 450), () => _searchAddress(value));
  }

  Future<void> _searchAddress(String query) async {
    setState(() => _searching = true);
    try {
      final list = await _NominatimService.search(query);
      if (!mounted) return;
      setState(() => _suggestions = list);
    } catch (_) {
      if (!mounted) return;
      setState(() => _suggestions = const []);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _lookupCurrentPinAddress() async {
    setState(() => _resolvingAddress = true);
    final addr = await _NominatimService.reverse(_center);
    if (!mounted) return;
    setState(() {
      _resolvingAddress = false;
      if (addr != null && addr.isNotEmpty) {
        _resolvedAddress = addr;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final location = ref.watch(locationProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chọn vị trí quán ăn'),
      ),
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapCtrl,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: _zoom,
              minZoom: 4,
              maxZoom: 19,
              onPositionChanged: (pos, hasGesture) {
                if (pos.center != null) {
                  setState(() => _center = pos.center!);
                }
                if (pos.zoom != null) {
                  _zoom = pos.zoom!;
                }
              },
              onTap: (_, point) {
                setState(() => _center = point);
                _mapCtrl.move(point, _zoom);
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.foodnearme.app',
              ),
            ],
          ),

          // Ghim đỏ cố định chính giữa bản đồ để kéo thả bản đồ cực dễ
          IgnorePointer(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 36),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Kéo bản đồ để đặt đúng vị trí quán',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Icon(
                      Icons.location_pin,
                      color: AppColors.primary,
                      size: 48,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Thanh tìm địa chỉ cụ thể ở trên cùng
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Column(
              children: [
                Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white,
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: _onQueryChanged,
                    textInputAction: TextInputAction.search,
                    onSubmitted: _searchAddress,
                    decoration: InputDecoration(
                      hintText: 'Nhập địa chỉ cụ thể (số nhà, tên đường...)',
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 14),
                      prefixIcon: const Icon(Icons.search_rounded,
                          color: AppColors.primary),
                      suffixIcon: _searching
                          ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                          width: 16,
                          height: 16,
                          child:
                          CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                          : (_searchCtrl.text.isNotEmpty
                          ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _suggestions = const []);
                        },
                      )
                          : null),
                    ),
                  ),
                ),
                if (_suggestions.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 220),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(color: Colors.black26, blurRadius: 8),
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _suggestions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, idx) {
                        final item = _suggestions[idx];
                        return ListTile(
                          dense: true,
                          leading: const Icon(Icons.place_rounded,
                              color: AppColors.primary),
                          title: Text(
                            item.displayName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            final p = LatLng(item.lat, item.lng);
                            setState(() {
                              _center = p;
                              _resolvedAddress = item.displayName;
                              _searchCtrl.text = item.displayName;
                              _suggestions = const [];
                            });
                            _mapCtrl.move(p, 17.5);
                            _zoom = 17.5;
                          },
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),

          // Cụm nút zoom & vị trí hiện tại
          Positioned(
            right: 12,
            bottom: 165,
            child: Column(
              children: [
                _MiniMapIconBtn(
                  icon: Icons.add_rounded,
                  tooltip: 'Phóng to',
                  onTap: () {
                    _zoom = (_zoom + 1).clamp(4.0, 19.0);
                    _mapCtrl.move(_center, _zoom);
                  },
                ),
                const SizedBox(height: 8),
                _MiniMapIconBtn(
                  icon: Icons.remove_rounded,
                  tooltip: 'Thu nhỏ',
                  onTap: () {
                    _zoom = (_zoom - 1).clamp(4.0, 19.0);
                    _mapCtrl.move(_center, _zoom);
                  },
                ),
                if (location.hasLocation) ...[
                  const SizedBox(height: 8),
                  _MiniMapIconBtn(
                    icon: Icons.my_location_rounded,
                    tooltip: 'Về vị trí hiện tại',
                    onTap: () {
                      final me = LatLng(location.lat!, location.lng!);
                      setState(() => _center = me);
                      _mapCtrl.move(me, 17);
                      _zoom = 17;
                    },
                  ),
                ],
              ],
            ),
          ),

          // Thẻ xác nhận tọa độ & địa chỉ ở dưới cùng
          Positioned(
            left: 12,
            right: 12,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.pin_drop_rounded,
                          color: AppColors.primary, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Tọa độ: ${_center.latitude.toStringAsFixed(5)}, ${_center.longitude.toStringAsFixed(5)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _resolvingAddress
                            ? null
                            : _lookupCurrentPinAddress,
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: Text(
                          _resolvingAddress
                              ? 'Đang lấy địa chỉ...'
                              : 'Lấy tên đường',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_resolvedAddress != null &&
                      _resolvedAddress!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      _resolvedAddress!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop(
                          _PickedLocationResult(
                            point: _center,
                            address: _resolvedAddress,
                          ),
                        );
                      },
                      icon: const Icon(Icons.check_circle_rounded),
                      label: const Text(
                        'Xác nhận vị trí này',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMapIconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _MiniMapIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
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
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 20, color: AppColors.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _OpeningHoursSliderCard extends StatelessWidget {
  final int openMinutes;
  final int closeMinutes;
  final bool overnight;
  final bool liveIsOpen;
  final DateTime now;
  final void Function(int startMinutes, int endMinutes) onRangeChanged;
  final ValueChanged<bool> onOvernightChanged;
  final VoidCallback onTapOpenTime;
  final VoidCallback onTapCloseTime;
  final void Function(int start, int end, bool overnight) onPresetSelected;

  const _OpeningHoursSliderCard({
    required this.openMinutes,
    required this.closeMinutes,
    required this.overnight,
    required this.liveIsOpen,
    required this.now,
    required this.onRangeChanged,
    required this.onOvernightChanged,
    required this.onTapOpenTime,
    required this.onTapCloseTime,
    required this.onPresetSelected,
  });

  int _snap15(double raw) => ((raw / 15).round() * 15).clamp(0, 1440);

  @override
  Widget build(BuildContext context) {
    final nowText =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final statusColor = liveIsOpen ? AppColors.success : AppColors.error;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule_rounded,
                  color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Giờ mở cửa (kéo thả)',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Text(
                  liveIsOpen
                      ? '● Đang mở ($nowText)'
                      : '● Đã đóng ($nowText)',
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _TimePill(
                  label: 'Mở cửa',
                  timeText: OpeningHoursUtils.formatMinutes(openMinutes),
                  onTap: onTapOpenTime,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10),
                child: Icon(Icons.arrow_forward_rounded,
                    color: AppColors.textSecondary, size: 18),
              ),
              Expanded(
                child: _TimePill(
                  label: overnight ? 'Đóng cửa (hôm sau)' : 'Đóng cửa',
                  timeText: OpeningHoursUtils.formatMinutes(closeMinutes),
                  onTap: onTapCloseTime,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (!overnight) ...[
            RangeSlider(
              values: RangeValues(
                openMinutes.clamp(0, 1425).toDouble(),
                closeMinutes.clamp(15, 1440).toDouble(),
              ),
              min: 0,
              max: 1440,
              divisions: 96,
              activeColor: AppColors.primary,
              inactiveColor: AppColors.primary.withOpacity(0.18),
              labels: RangeLabels(
                OpeningHoursUtils.formatMinutes(openMinutes),
                OpeningHoursUtils.formatMinutes(closeMinutes),
              ),
              onChanged: (values) {
                var start = _snap15(values.start).clamp(0, 1425);
                var end = _snap15(values.end).clamp(15, 1440);
                if (end <= start) {
                  end = (start + 15).clamp(15, 1440);
                }
                onRangeChanged(start, end);
              },
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('00:00',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  Text('06:00',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  Text('12:00',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  Text('18:00',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                  Text('24:00',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 4),
            Text(
              'Mở từ ${OpeningHoursUtils.formatMinutes(openMinutes)} tối đến ${OpeningHoursUtils.formatMinutes(closeMinutes)} sáng hôm sau',
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary),
            ),
            Slider(
              value: openMinutes.clamp(600, 1425).toDouble(),
              min: 600,
              max: 1425,
              divisions: 55,
              activeColor: AppColors.primary,
              label: 'Mở: ${OpeningHoursUtils.formatMinutes(openMinutes)}',
              onChanged: (v) =>
                  onRangeChanged(_snap15(v).clamp(600, 1425), closeMinutes),
            ),
            Slider(
              value: closeMinutes.clamp(0, 540).toDouble(),
              min: 0,
              max: 540,
              divisions: 36,
              activeColor: AppColors.secondary,
              label: 'Đóng: ${OpeningHoursUtils.formatMinutes(closeMinutes)}',
              onChanged: (v) =>
                  onRangeChanged(openMinutes, _snap15(v).clamp(0, 540)),
            ),
          ],

          const SizedBox(height: 8),

          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              ActionChip(
                label: const Text('07:00 - 21:00',
                    style: TextStyle(fontSize: 11.5)),
                onPressed: () => onPresetSelected(7 * 60, 21 * 60, false),
              ),
              ActionChip(
                label: const Text('08:00 - 22:00',
                    style: TextStyle(fontSize: 11.5)),
                onPressed: () => onPresetSelected(8 * 60, 22 * 60, false),
              ),
              ActionChip(
                label: const Text('10:00 - 23:00',
                    style: TextStyle(fontSize: 11.5)),
                onPressed: () => onPresetSelected(10 * 60, 23 * 60, false),
              ),
              ActionChip(
                label: const Text('18:00 - 02:00',
                    style: TextStyle(fontSize: 11.5)),
                onPressed: () => onPresetSelected(18 * 60, 2 * 60, true),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: const Text(
              'Mở cửa qua đêm (sau 00:00)',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            value: overnight,
            activeColor: AppColors.primary,
            onChanged: onOvernightChanged,
          ),
          const Text(
            'Trạng thái Mở cửa / Đóng cửa sẽ tự động cập nhật theo đồng hồ thực tế.',
            style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _TimePill extends StatelessWidget {
  final String label;
  final String timeText;
  final VoidCallback onTap;

  const _TimePill({
    required this.label,
    required this.timeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.primary.withOpacity(0.07),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withOpacity(0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                Text(
                  timeText,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const Spacer(),
                const Icon(Icons.edit_rounded,
                    size: 14, color: AppColors.primary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RestaurantImagePicker extends StatelessWidget {
  final String? imageUrl;
  final XFile? selectedImage;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const _RestaurantImagePicker({
    required this.imageUrl,
    required this.selectedImage,
    required this.onPick,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = selectedImage != null || (imageUrl?.isNotEmpty == true);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: onPick,
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(hasImage ? 'Đổi ảnh quán' : 'Chọn ảnh quán từ thiết bị'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 52),
            side: BorderSide(color: AppColors.primary.withOpacity(0.35)),
            foregroundColor: AppColors.primary,
          ),
        ),
        if (hasImage) ...[
          const SizedBox(height: 10),
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: selectedImage != null
                    ? Image.file(
                  File(selectedImage!.path),
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                )
                    : Image.network(
                  imageUrl!,
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 180,
                    width: double.infinity,
                    color: AppColors.surfaceVariant,
                    child: const Icon(Icons.broken_image_outlined),
                  ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: InkWell(
                  onTap: onRemove,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      shape: BoxShape.circle,
                    ),
                    child:
                    const Icon(Icons.close, color: Colors.white, size: 18),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}