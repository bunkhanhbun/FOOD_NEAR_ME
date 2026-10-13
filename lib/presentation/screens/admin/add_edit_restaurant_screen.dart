import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../data/models/restaurant_model.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/auth_provider.dart';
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
  final _nameCtrl    = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _phoneCtrl   = TextEditingController();
  final _hoursCtrl   = TextEditingController();
  final _descCtrl  = TextEditingController();
  final _picker = ImagePicker();
  XFile? _selectedImage;
  String? _imageUrl;
  String _category   = 'com';
  double? _lat;
  double? _lng;
  final List<String> _hashtags = [];
  final _hashtagCtrl = TextEditingController();
  bool _isOpen = true;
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
      _hoursCtrl.text = restaurant.openingHours ?? '';
      _descCtrl.text = restaurant.description ?? '';
      _imageUrl = restaurant.imageUrl;
      _category = restaurant.category;
      _lat = restaurant.lat;
      _lng = restaurant.lng;
      _isOpen = restaurant.isOpen;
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
    _hoursCtrl.dispose();
    _hashtagCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.restaurantId != null;
    final location = ref.watch(locationProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit
            ? AppStrings.editRestaurant
            : AppStrings.addRestaurant),
      ),
      body: _initialLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Name
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                  labelText: 'Tên quán',
                  prefixIcon: Icon(Icons.restaurant_rounded)),
            ),
            const SizedBox(height: 12),

            // Address
            TextField(
              controller: _addressCtrl,
              decoration: const InputDecoration(
                  labelText: 'Địa chỉ',
                  prefixIcon: Icon(Icons.location_on_rounded)),
            ),
            const SizedBox(height: 12),

            // Phone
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

            // Description
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mô tả quán',
                prefixIcon: Icon(Icons.description_outlined),
                hintText: 'Giới thiệu về quán...',
              ),
            ),
            const SizedBox(height: 12),

            // Opening hours
            TextField(
              controller: _hoursCtrl,
              decoration: const InputDecoration(
                  labelText: 'Giờ mở cửa (vd: 7:00 - 22:00)',
                  prefixIcon: Icon(Icons.access_time_rounded)),
            ),
            const SizedBox(height: 16),

            // Category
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
                  onSelected: (_) =>
                      setState(() => _category = value),
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                      color: selected
                          ? Colors.white
                          : AppColors.textPrimary),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Is Open
            SwitchListTile(
              title: const Text('Đang mở cửa'),
              value: _isOpen,
              onChanged: (v) => setState(() => _isOpen = v),
              activeColor: AppColors.primary,
            ),
            const SizedBox(height: 16),

            // Hashtags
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
                        _hashtags.add('#$tag');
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
            const SizedBox(height: 16),

            // Map to pick location
            const Text('Chọn vị trí trên bản đồ',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              _lat != null && _lng != null
                  ? '✅ Đã chọn: ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}'
                  : AppStrings.tapMapToPin,
              style: TextStyle(
                color: _lat != null
                    ? AppColors.success
                    : AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 250,
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(
                      _lat ?? location.lat ?? 21.0285,
                      _lng ?? location.lng ?? 105.8542,
                    ),
                    initialZoom: 15,
                    onTap: (_, point) {
                      setState(() {
                        _lat = point.latitude;
                        _lng = point.longitude;
                      });
                    },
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
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.location_pin,
                              color: AppColors.primary,
                              size: 40,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Save Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : _save,
                child: _loading
                    ? const CircularProgressIndicator(
                    color: Colors.white)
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

    final restaurantId = widget.restaurantId ??
        DateTime.now().millisecondsSinceEpoch.toString();
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = FirebaseStorage.instance
        .ref()
        .child('restaurant_images')
        .child(restaurantId)
        .child(fileName);

    await ref.putFile(
      File(_selectedImage!.path),
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return ref.getDownloadURL();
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
        const SnackBar(
            content: Text('Vui lòng chọn vị trí trên bản đồ')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final oldRestaurant = _editingRestaurant;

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
        isOpen: _isOpen,
        openingHours: _hoursCtrl.text.trim().isNotEmpty
            ? _hoursCtrl.text.trim()
            : null,
        phone: _phoneCtrl.text.trim().isNotEmpty
            ? _phoneCtrl.text.trim()
            : null,
        hashtags: List<String>.from(_hashtags),
        featuredDishes: oldRestaurant?.featuredDishes ?? [],
        imageUrl: await _resolveRestaurantImageUrl(),
        description: _descCtrl.text.trim().isNotEmpty
            ? _descCtrl.text.trim()
            : null,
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
      setState(() => _loading = false);
    }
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
                    child: const Icon(Icons.close, color: Colors.white, size: 18),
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
