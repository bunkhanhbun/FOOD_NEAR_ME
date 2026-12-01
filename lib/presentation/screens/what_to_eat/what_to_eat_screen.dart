import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../providers/eat_provider.dart';

const _categories = [
  ('all', '🍽️', 'Tất cả'),
  ('com', '🍚', 'Cơm'),
  ('bun', '🍜', 'Bún/Phở'),
  ('trasua', '🧋', 'Trà sữa'),
  ('anvat', '🍢', 'Ăn vặt'),
];

class WhatToEatScreen extends ConsumerStatefulWidget {
  const WhatToEatScreen({super.key});

  @override
  ConsumerState<WhatToEatScreen> createState() => _WhatToEatScreenState();
}

class _WhatToEatScreenState extends ConsumerState<WhatToEatScreen> {
  String _category = 'all';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(eatCandidatesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Hôm nay ăn gì?'), centerTitle: true),
      body: async.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Không tải được món ăn: $e'),
          ),
        ),
        data: _buildContent,
      ),
    );
  }

  Widget _buildContent(List<EatItem> all) {
    if (all.isEmpty) {
      return const _EmptyBox(
        'Chưa có món nào từ các quán đang mở cửa.\n'
            'Bạn hãy thêm món trong Admin Dashboard nhé.',
      );
    }

    final items = _category == 'all'
        ? all
        : all.where((e) => e.category == _category).toList();

    // Flash Sale lên đầu, món giảm nhiều nhất trước
    final flash = items.where((e) => e.dish.isFlashSaleActive).toList()
      ..sort((a, b) =>
          b.dish.discountPercent.compareTo(a.dish.discountPercent));
    final others = items.where((e) => !e.dish.isFlashSaleActive).toList();

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () async {
        ref.invalidate(eatCandidatesProvider);
        await ref.read(eatCandidatesProvider.future);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _buildCategoryChips()),
          if (items.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyBox('Không có món nào thuộc danh mục này.'),
            )
          else ...[
            if (flash.isNotEmpty) ..._section('⚡ Đang Flash Sale', flash),
            if (others.isNotEmpty)
              ..._section(
                  flash.isEmpty ? 'Tất cả món' : 'Các món khác', others),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  Widget _buildCategoryChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: [
          for (final c in _categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('${c.$2} ${c.$3}'),
                selected: _category == c.$1,
                showCheckmark: false,
                selectedColor: AppColors.primary,
                labelStyle: TextStyle(
                  color:
                  _category == c.$1 ? Colors.white : AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _category = c.$1),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _section(String title, List<EatItem> list) => [
    SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
        child: Text(
          '$title (${list.length})',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    ),
    SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.76,
        ),
        delegate: SliverChildBuilderDelegate(
              (_, i) => _DishCard(item: list[i]),
          childCount: list.length,
        ),
      ),
    ),
  ];
}

// ── Thẻ món ────────────────────────────────────────────────

class _DishCard extends StatelessWidget {
  final EatItem item;
  const _DishCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final dish = item.dish;
    final hasImage = dish.imageUrl != null && dish.imageUrl!.isNotEmpty;
    final flash = dish.isFlashSaleActive;

    return GestureDetector(
      onTap: () => context.push('/restaurant/${item.restaurantId}'),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: flash
                ? AppColors.flashSale.withOpacity(0.35)
                : AppColors.divider,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius:
              const BorderRadius.vertical(top: Radius.circular(15)),
              child: Stack(
                children: [
                  hasImage
                      ? CachedNetworkImage(
                    imageUrl: dish.imageUrl!,
                    height: 110,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => const _ImageFallback(),
                  )
                      : const _ImageFallback(),
                  if (flash)
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.flashSale,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '⚡ Flash Sale',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (flash && dish.discountPercent > 0)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '-${dish.discountPercent.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: AppColors.flashSale,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dish.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '🏪 ${item.restaurantName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        '${dish.displayPrice.toStringAsFixed(0)}đ',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      if (dish.salePrice != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${dish.originalPrice.toStringAsFixed(0)}đ',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            decoration: TextDecoration.lineThrough,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  const _ImageFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 110,
      width: double.infinity,
      color: AppColors.primary.withOpacity(0.08),
      child: const Icon(
        Icons.restaurant_menu_rounded,
        size: 40,
        color: AppColors.primary,
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  final String message;
  const _EmptyBox(this.message);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, height: 1.4),
        ),
      ),
    );
  }
}