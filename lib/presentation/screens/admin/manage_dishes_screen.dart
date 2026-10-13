import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../data/models/restaurant_model.dart';
import '../../../domain/entities/restaurant.dart';
import 'package:food_near_me/presentation/providers/auth_provider.dart';
import 'package:food_near_me/presentation/providers/restaurant_provider.dart';

// ✅ Dùng StreamProvider để real-time
final dishesProvider = StreamProvider.family<Restaurant?, String>(
      (ref, restaurantId) => ref
      .read(restaurantRepositoryProvider)
      .watchRestaurants()
      .map((list) => list.firstWhere(
        (r) => r.id == restaurantId,
    orElse: () => throw Exception('Not found'),
  ))
      .handleError((_) => null),
);

class ManageDishesScreen extends ConsumerStatefulWidget {
  final String restaurantId;
  const ManageDishesScreen({super.key, required this.restaurantId});

  @override
  ConsumerState<ManageDishesScreen> createState() =>
      _ManageDishesScreenState();
}

class _ManageDishesScreenState
    extends ConsumerState<ManageDishesScreen> {

  @override
  Widget build(BuildContext context) {
    // ✅ Dùng stream thay vì future để real-time
    final restaurantAsync =
    ref.watch(dishesProvider(widget.restaurantId));

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.manageDishes),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showAddDishSheet(context),
          ),
        ],
      ),
      body: restaurantAsync.when(
        data: (restaurant) {
          if (restaurant == null) {
            return const Center(child: Text('Không tìm thấy quán'));
          }
          if (restaurant.featuredDishes.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('🍽️', style: TextStyle(fontSize: 48)),
                  SizedBox(height: 12),
                  Text('Chưa có món ăn nào',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  SizedBox(height: 8),
                  Text('Nhấn + để thêm món',
                      style:
                      TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: restaurant.featuredDishes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) => _DishTile(
              dish: restaurant.featuredDishes[i],
              restaurantId: widget.restaurantId,
            ),
          );
        },
        loading: () =>
        const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi: $e')),
      ),
    );
  }

  void _showAddDishSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) =>
          _AddDishSheet(restaurantId: widget.restaurantId),
    );
  }
}

class _DishTile extends ConsumerWidget {
  final FeaturedDish dish;
  final String restaurantId;
  const _DishTile({required this.dish, required this.restaurantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GestureDetector(
      onTap: () => _showDishDetail(context, ref),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: dish.isFlashSale
                ? AppColors.flashSale.withOpacity(0.3)
                : AppColors.divider,
          ),
        ),
        child: Row(
          children: [
            // Ảnh món
            if (dish.imageUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  dish.imageUrl!,
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      _PlaceholderDish(),
                ),
              )
            else
              _PlaceholderDish(),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(dish.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600)),
                  if (dish.description?.isNotEmpty == true)
                    Text(
                      dish.description!,
                      style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        '${dish.originalPrice.toStringAsFixed(0)}đ',
                        style: TextStyle(
                          color: dish.salePrice != null
                              ? AppColors.textHint
                              : AppColors.primary,
                          decoration: dish.salePrice != null
                              ? TextDecoration.lineThrough
                              : null,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      if (dish.salePrice != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${dish.salePrice!.toStringAsFixed(0)}đ',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Actions
            Column(
              children: [
                // Flash toggle
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('⚡',
                        style: TextStyle(fontSize: 12)),
                    Switch(
                      // Dùng isFlashSaleActive để sale hết hạn sẽ tự hiện OFF.
                      // Bật lại sẽ tạo hạn mới 24 giờ trong toggleFlashSale().
                      value: dish.isFlashSaleActive,
                      onChanged: (v) => ref
                          .read(restaurantRepositoryProvider)
                          .toggleFlashSale(
                          restaurantId, dish.id, v),
                      activeColor: AppColors.flashSale,
                      materialTapTargetSize:
                      MaterialTapTargetSize.shrinkWrap,
                    ),
                  ],
                ),
                // Edit + Delete
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () =>
                          _showEditDishSheet(context, ref),
                      child: const Icon(Icons.edit_rounded,
                          size: 18, color: AppColors.secondary),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () =>
                          _confirmDeleteDish(context, ref),
                      child: const Icon(Icons.delete_rounded,
                          size: 18, color: AppColors.error),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _PlaceholderDish() => Container(
    width: 56,
    height: 56,
    decoration: BoxDecoration(
      color: AppColors.surfaceVariant,
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Icon(Icons.fastfood_rounded,
        color: AppColors.textHint, size: 24),
  );

  void _showDishDetail(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _DishDetailSheet(dish: dish),
    );
  }

  void _showEditDishSheet(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _EditDishSheet(
          dish: dish, restaurantId: restaurantId),
    );
  }

  void _confirmDeleteDish(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Xóa món ăn'),
        content:
        Text('Xóa món "${dish.name}" khỏi quán?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ref
                  .read(restaurantRepositoryProvider)
                  .deleteDish(restaurantId, dish.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ Đã xóa món'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
  }
}

// ── Dish Detail Sheet ──────────────────────────────────────
class _DishDetailSheet extends StatelessWidget {
  final FeaturedDish dish;
  const _DishDetailSheet({required this.dish});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (_, ctrl) => ListView(
        controller: ctrl,
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Ảnh
          if (dish.imageUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                dish.imageUrl!,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 16),

          // Tên
          Text(dish.name,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),

          // Flash badge
          if (dish.isFlashSaleActive)
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.flashSale,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('⚡ Flash Sale đang diễn ra!',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700)),
            ),

          const SizedBox(height: 12),

          // Giá
          Row(
            children: [
              Text(
                '${dish.displayPrice.toStringAsFixed(0)}đ',
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary),
              ),
              if (dish.salePrice != null) ...[
                const SizedBox(width: 12),
                Text(
                  '${dish.originalPrice.toStringAsFixed(0)}đ',
                  style: const TextStyle(
                    color: AppColors.textHint,
                    decoration: TextDecoration.lineThrough,
                    fontSize: 16,
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),

          // Mô tả
          if (dish.description?.isNotEmpty == true) ...[
            const Text('Mô tả',
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            Text(dish.description!,
                style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.6)),
          ],

          const SizedBox(height: 16),

          // Rating
          Row(
            children: [
              const Icon(Icons.star_rounded,
                  color: AppColors.accent),
              const SizedBox(width: 6),
              Text(
                dish.rating.toStringAsFixed(1),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(width: 6),
              Text('(${dish.reviewCount} đánh giá)',
                  style: const TextStyle(
                      color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Edit Dish Sheet ────────────────────────────────────────
class _EditDishSheet extends ConsumerStatefulWidget {
  final FeaturedDish dish;
  final String restaurantId;
  const _EditDishSheet(
      {required this.dish, required this.restaurantId});

  @override
  ConsumerState<_EditDishSheet> createState() =>
      _EditDishSheetState();
}

class _EditDishSheetState extends ConsumerState<_EditDishSheet> {
  late TextEditingController _nameCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _salePriceCtrl;
  late TextEditingController _descCtrl;
  final _picker = ImagePicker();
  XFile? _selectedImage;
  String? _imageUrl;
  late bool _isFlashSale;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.dish.name);
    _priceCtrl = TextEditingController(
        text: widget.dish.originalPrice.toStringAsFixed(0));
    _salePriceCtrl = TextEditingController(
        text: widget.dish.salePrice?.toStringAsFixed(0) ?? '');
    _imageUrl = widget.dish.imageUrl;
    _descCtrl = TextEditingController(
        text: widget.dish.description ?? '');
    _isFlashSale = widget.dish.isFlashSale;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _salePriceCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20,
          MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Chỉnh sửa món ăn',
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(labelText: 'Tên món'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                  const InputDecoration(labelText: 'Giá gốc'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _salePriceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Giá ưu đãi'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _DishImagePicker(
            imageUrl: _imageUrl,
            selectedImage: _selectedImage,
            onPick: _pickDishImage,
            onRemove: () {
              setState(() {
                _selectedImage = null;
                _imageUrl = null;
              });
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            decoration:
            const InputDecoration(labelText: 'Mô tả món'),
          ),
          const SizedBox(height: 10),
          SwitchListTile(
            title: const Text('⚡ Flash Sale'),
            value: _isFlashSale,
            onChanged: (v) => setState(() => _isFlashSale = v),
            activeColor: AppColors.flashSale,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : _save,
              child: _loading
                  ? const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
                  : const Text('Lưu thay đổi'),
            ),
          ),
        ],
      ),
    );
  }


  Future<void> _pickDishImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedImage = picked);
  }

  Future<String?> _resolveDishImageUrl(String dishId) async {
    if (_selectedImage == null) return _imageUrl;

    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = FirebaseStorage.instance
        .ref()
        .child('dish_images')
        .child(widget.restaurantId)
        .child(dishId)
        .child(fileName);

    await ref.putFile(
      File(_selectedImage!.path),
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }

  Future<void> _save() async {
    setState(() => _loading = true);
    try {
      final updatedDish = FeaturedDishModel(
        id: widget.dish.id,
        name: _nameCtrl.text.trim(),
        originalPrice: double.tryParse(_priceCtrl.text) ??
            widget.dish.originalPrice,
        salePrice: _salePriceCtrl.text.isNotEmpty
            ? double.tryParse(_salePriceCtrl.text)
            : null,
        imageUrl: await _resolveDishImageUrl(widget.dish.id),
        description: _descCtrl.text.trim().isNotEmpty
            ? _descCtrl.text.trim()
            : null,
        category: widget.dish.category,
        isFlashSale: _isFlashSale,
        flashSaleEnd: _isFlashSale
            ? DateTime.now().add(const Duration(hours: 24))
            : null,
      );

      await ref
          .read(restaurantRepositoryProvider)
          .updateDish(widget.restaurantId, updatedDish);

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Cập nhật thành công!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

}

class _AddDishSheet extends ConsumerStatefulWidget {
  final String restaurantId;
  const _AddDishSheet({required this.restaurantId});

  @override
  ConsumerState<_AddDishSheet> createState() => _AddDishSheetState();
}

class _AddDishSheetState extends ConsumerState<_AddDishSheet> {
  final _nameCtrl      = TextEditingController();
  final _priceCtrl     = TextEditingController();
  final _salePriceCtrl = TextEditingController();
  final _descCtrl  = TextEditingController();
  final _picker = ImagePicker();
  XFile? _selectedImage;
  String? _imageUrl;
  bool _isFlashSale    = false;
  bool _loading        = false;
  String _category     = 'com';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _salePriceCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 20, 20,
          MediaQuery.of(context).viewInsets.bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(AppStrings.addDish,
              style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),

          // Tên món
          TextField(
            controller: _nameCtrl,
            decoration: const InputDecoration(
              labelText: 'Tên món ăn',
              prefixIcon: Icon(Icons.fastfood_rounded),
            ),
          ),
          const SizedBox(height: 12),

          // Giá
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Giá gốc (đ)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _salePriceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'Giá ưu đãi (đ)'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          _DishImagePicker(
            imageUrl: _imageUrl,
            selectedImage: _selectedImage,
            onPick: _pickDishImage,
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
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Mô tả món ăn',
              prefixIcon: Icon(Icons.description_outlined),
            ),
          ),

          const SizedBox(height: 12),
          // Flash Sale
          SwitchListTile(
            title: const Text('⚡ Flash Sale'),
            value: _isFlashSale,
            onChanged: (v) => setState(() => _isFlashSale = v),
            activeColor: AppColors.flashSale,
            contentPadding: EdgeInsets.zero,
          ),
          const SizedBox(height: 16),

          // Thêm button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : _save,
              child: _loading
                  ? const SizedBox(
                  width: 20, height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2))
                  : const Text('Thêm món'),
            ),
          ),
        ],
      ),
    );
  }


  Future<void> _pickDishImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    setState(() => _selectedImage = picked);
  }

  Future<String?> _resolveDishImageUrl(String dishId) async {
    if (_selectedImage == null) return _imageUrl;

    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final ref = FirebaseStorage.instance
        .ref()
        .child('dish_images')
        .child(widget.restaurantId)
        .child(dishId)
        .child(fileName);

    await ref.putFile(
      File(_selectedImage!.path),
      SettableMetadata(contentType: 'image/jpeg'),
    );
    return ref.getDownloadURL();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên món')),
      );
      return;
    }
    if (_priceCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập giá')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final dishId = DateTime.now().millisecondsSinceEpoch.toString();
      final dish = FeaturedDishModel(
        id: dishId,
        name: _nameCtrl.text.trim(),
        originalPrice: double.tryParse(_priceCtrl.text) ?? 0,
        salePrice: _salePriceCtrl.text.isNotEmpty
            ? double.tryParse(_salePriceCtrl.text)
            : null,
        category: _category,
        isFlashSale: _isFlashSale,

        imageUrl: await _resolveDishImageUrl(dishId),

        description: _descCtrl.text.trim().isNotEmpty
            ? _descCtrl.text.trim()
            : null,

        flashSaleEnd: _isFlashSale
            ? DateTime.now().add(const Duration(hours: 24))
            : null,
      );

      await ref
          .read(restaurantRepositoryProvider)
          .addDish(widget.restaurantId, dish);

      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Thêm món thành công!'),
            backgroundColor: AppColors.success,
          ),
        );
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

class _DishImagePicker extends StatelessWidget {
  final String? imageUrl;
  final XFile? selectedImage;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  const _DishImagePicker({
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
          label: Text(hasImage ? 'Đổi ảnh món' : 'Chọn ảnh món từ thiết bị'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            side: BorderSide(color: AppColors.primary.withOpacity(0.35)),
            foregroundColor: AppColors.primary,
          ),
        ),
        if (hasImage) ...[
          const SizedBox(height: 10),
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: selectedImage != null
                    ? Image.file(
                  File(selectedImage!.path),
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                )
                    : Image.network(
                  imageUrl!,
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 150,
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
