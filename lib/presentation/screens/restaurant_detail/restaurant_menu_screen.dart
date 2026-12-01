import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/constants/app_colors.dart';
import '../../../domain/entities/restaurant.dart';

class RestaurantMenuScreen extends StatefulWidget {
  final String restaurantName;
  final List<FeaturedDish> dishes;

  const RestaurantMenuScreen({
    super.key,
    required this.restaurantName,
    required this.dishes,
  });

  @override
  State<RestaurantMenuScreen> createState() => _RestaurantMenuScreenState();
}

class _RestaurantMenuScreenState extends State<RestaurantMenuScreen> {
  String _selectedCategory = 'Tất cả';
  String _searchQuery = '';
  final _searchCtrl = TextEditingController();

  static const List<({String label, List<String> keywords})> _categoryRules = [
    (label: 'Cơm', keywords: ['cơm', 'com']),
    (label: 'Bún', keywords: ['bún', 'bun']),
    (label: 'Phở', keywords: ['phở', 'pho']),
    (label: 'Bánh mì', keywords: ['bánh mì', 'banh mi']),
    (label: 'Mì / Hủ tiếu', keywords: ['mì', 'mi ', 'hủ tiếu', 'hu tieu', 'miến']),
    (label: 'Lẩu / Nướng', keywords: ['lẩu', 'lau', 'nướng', 'nuong', 'bbq']),
    (label: 'Đồ uống', keywords: ['trà', 'tra', 'cà phê', 'cafe', 'nước', 'sinh tố', 'ép']),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _detectCategory(FeaturedDish dish) {
    final text = '${dish.name} ${dish.description ?? ''}'.toLowerCase();
    for (final rule in _categoryRules) {
      if (rule.keywords.any((kw) => text.contains(kw))) {
        return rule.label;
      }
    }
    return 'Món khác';
  }

  List<String> get _availableCategories {
    final cats = <String>{'Tất cả'};
    if (widget.dishes.any((d) => d.isFlashSaleActive)) {
      cats.add('⚡ Flash Sale');
    }
    for (final dish in widget.dishes) {
      cats.add(_detectCategory(dish));
    }
    return cats.toList();
  }

  List<FeaturedDish> get _filteredAndSortedDishes {
    final q = _searchQuery.trim().toLowerCase();

    final filtered = widget.dishes.where((dish) {
      // Lọc theo từ khóa
      if (q.isNotEmpty) {
        final matchText =
        '${dish.name} ${dish.description ?? ''}'.toLowerCase();
        if (!matchText.contains(q)) return false;
      }

      // Lọc theo danh mục
      if (_selectedCategory == 'Tất cả') return true;
      if (_selectedCategory == '⚡ Flash Sale') return dish.isFlashSaleActive;
      return _detectCategory(dish) == _selectedCategory;
    }).toList();

    // Món đang Flash Sale luôn đưa lên đầu
    filtered.sort((a, b) {
      final aFlash = a.isFlashSaleActive ? 1 : 0;
      final bFlash = b.isFlashSaleActive ? 1 : 0;
      if (aFlash != bFlash) return bFlash.compareTo(aFlash);
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final categories = _availableCategories;
    final items = _filteredAndSortedDishes;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Thực đơn đầy đủ',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            Text(
              widget.restaurantName,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // ── Ô tìm kiếm trong thực đơn ──
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Container(
              height: 42,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded,
                      color: AppColors.textHint, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      decoration: const InputDecoration(
                        hintText: 'Tìm món trong quán...',
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_searchQuery.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                      child: const Icon(Icons.close_rounded,
                          size: 18, color: AppColors.textHint),
                    ),
                ],
              ),
            ),
          ),

          // ── Thanh lọc danh mục (Tất cả, Flash Sale, Cơm, Bún...) ──
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final cat = categories[i];
                final isSelected = cat == _selectedCategory;
                final isFlash = cat == '⚡ Flash Sale';

                return ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                  selectedColor: isFlash
                      ? AppColors.flashSale
                      : AppColors.primary,
                  backgroundColor: AppColors.surface,
                  labelStyle: TextStyle(
                    color: isSelected
                        ? Colors.white
                        : (isFlash
                        ? AppColors.flashSale
                        : AppColors.textPrimary),
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  side: BorderSide(
                    color: isSelected
                        ? Colors.transparent
                        : (isFlash
                        ? AppColors.flashSale.withOpacity(0.4)
                        : AppColors.divider),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // ── Danh sách món ăn ──
          Expanded(
            child: items.isEmpty
                ? const Center(
              child: Text(
                'Không có món nào phù hợp',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              itemCount: items.length,
              itemBuilder: (_, index) {
                final dish = items[index];
                return _MenuFullDishCard(
                  dish: dish,
                  index: index,
                  onTap: () => _openDishDetail(context, dish),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openDishDetail(BuildContext context, FeaturedDish dish) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (dish.imageUrl != null && dish.imageUrl!.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: CachedNetworkImage(
                  imageUrl: dish.imageUrl!,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
            ],
            Text(
              dish.name,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  '${dish.displayPrice.toStringAsFixed(0)}đ',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: dish.isFlashSaleActive
                        ? AppColors.flashSale
                        : AppColors.primary,
                  ),
                ),
                if (dish.salePrice != null) ...[
                  const SizedBox(width: 10),
                  Text(
                    '${dish.originalPrice.toStringAsFixed(0)}đ',
                    style: const TextStyle(
                      color: AppColors.textHint,
                      decoration: TextDecoration.lineThrough,
                      fontSize: 15,
                    ),
                  ),
                ],
              ],
            ),
            if (dish.description?.isNotEmpty == true) ...[
              const SizedBox(height: 12),
              Text(
                dish.description!,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  height: 1.55,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuFullDishCard extends StatelessWidget {
  final FeaturedDish dish;
  final int index;
  final VoidCallback onTap;

  const _MenuFullDishCard({
    required this.dish,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSale = dish.isFlashSaleActive;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSale
              ? AppColors.flashSale.withOpacity(0.03)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSale
                ? AppColors.flashSale.withOpacity(0.35)
                : AppColors.divider,
            width: isSale ? 1.3 : 1,
          ),
        ),
        child: Row(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: dish.imageUrl != null && dish.imageUrl!.isNotEmpty
                      ? CachedNetworkImage(
                    imageUrl: dish.imageUrl!,
                    width: 80,
                    height: 80,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _fallback(),
                  )
                      : _fallback(),
                ),
                if (isSale)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.flashSale,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        '⚡ SALE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dish.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                  if (dish.description?.isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Text(
                      dish.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${dish.displayPrice.toStringAsFixed(0)}đ',
                        style: TextStyle(
                          color: isSale
                              ? AppColors.flashSale
                              : AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                      if (dish.salePrice != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${dish.originalPrice.toStringAsFixed(0)}đ',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            decoration: TextDecoration.lineThrough,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const Spacer(),
                      const Icon(Icons.star_rounded,
                          color: AppColors.accent, size: 14),
                      const SizedBox(width: 2),
                      Text(
                        dish.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate(delay: (index * 30).ms).fadeIn();
  }

  Widget _fallback() {
    return Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.fastfood_rounded,
          color: AppColors.textHint, size: 28),
    );
  }
}