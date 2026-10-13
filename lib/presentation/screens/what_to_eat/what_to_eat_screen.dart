import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/restaurant_provider.dart';

class WhatToEatScreen extends ConsumerStatefulWidget {
  const WhatToEatScreen({super.key});

  @override
  ConsumerState<WhatToEatScreen> createState() => _WhatToEatScreenState();
}

class _WhatToEatScreenState extends ConsumerState<WhatToEatScreen> {
  final _random = Random();
  ({FeaturedDish dish, String restaurantId, String restaurantName})? _selected;

  void _pickDish(
      List<({FeaturedDish dish, String restaurantId, String restaurantName})> items,
      ) {
    if (items.isEmpty) return;
    setState(() {
      _selected = items[_random.nextInt(items.length)];
    });
  }

  @override
  Widget build(BuildContext context) {
    final dishesAsync = ref.watch(todayDishSuggestionsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hôm nay ăn gì?'),
        centerTitle: true,
      ),
      body: dishesAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Không tải được món ăn: $e'),
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Chưa có món ăn nào. Bạn hãy thêm món trong Admin Dashboard trước nhé.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            );
          }

          final selected = _selected;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Column(
                    children: [
                      Text('🎲', style: TextStyle(fontSize: 54)),
                      SizedBox(height: 8),
                      Text(
                        'Không biết ăn gì hôm nay?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Bấm nút bên dưới, FoodNearMe sẽ chọn giúp bạn một món. Món Flash Sale sẽ được ưu tiên.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: () => _pickDish(items),
                  icon: const Icon(Icons.casino_rounded),
                  label: Text(selected == null ? 'Chọn món ngay' : 'Chọn lại món khác'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                if (selected == null)
                  const _HintBox()
                else
                  _SuggestedDishCard(item: selected),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _HintBox extends StatelessWidget {
  const _HintBox();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: const Text(
        'Gợi ý: Nếu không thích có thể nhấn nút "Chọn lại món khác" để FoodNearMe chọn giúp bạn một món khác nhé!',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      ),
    );
  }
}

class _SuggestedDishCard extends StatelessWidget {
  final ({FeaturedDish dish, String restaurantId, String restaurantName}) item;

  const _SuggestedDishCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final dish = item.dish;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (dish.imageUrl != null && dish.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: Image.network(
                dish.imageUrl!,
                height: 190,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _ImageFallback(dish: dish),
              ),
            )
          else
            _ImageFallback(dish: dish),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (dish.isFlashSaleActive)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: AppColors.flashSale.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      '⚡ Đang Flash Sale',
                      style: TextStyle(
                        color: AppColors.flashSale,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                Text(
                  dish.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '🏪 ${item.restaurantName}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 15,
                  ),
                ),
                if (dish.description != null && dish.description!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    dish.description!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text(
                      '${dish.displayPrice.toStringAsFixed(0)}đ',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (dish.salePrice != null)
                      Text(
                        '${dish.originalPrice.toStringAsFixed(0)}đ',
                        style: const TextStyle(
                          color: AppColors.textHint,
                          decoration: TextDecoration.lineThrough,
                        ),
                      ),
                    const Spacer(),
                    if (dish.discountPercent > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.flashSale.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '-${dish.discountPercent.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            color: AppColors.flashSale,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => context.push('/restaurant/${item.restaurantId}'),
                  icon: const Icon(Icons.storefront_rounded),
                  label: const Text('Xem quán này'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 46),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  final FeaturedDish dish;

  const _ImageFallback({required this.dish});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 190,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.08),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: const Icon(
        Icons.restaurant_menu_rounded,
        size: 64,
        color: AppColors.primary,
      ),
    );
  }
}
