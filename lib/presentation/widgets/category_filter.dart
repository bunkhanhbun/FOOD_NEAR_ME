import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import 'package:food_near_me/presentation/providers/restaurant_provider.dart';

class CategoryFilter extends ConsumerWidget {
  const CategoryFilter({super.key});

  static const _categories = [
    ('all',    '🍽️', 'Tất cả'),
    ('com',    '🍚', 'Cơm'),
    ('bun',    '🍜', 'Bún/Phở'),
    ('trasua', '🧋', 'Trà sữa'),
    ('anvat',  '🍢', 'Ăn vặt'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(restaurantFilterProvider);
    // ✅ currentCategory null = đang chọn "Tất cả"
    final currentCategory = filter.category;

    return SizedBox(
      height: 80,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final (value, emoji, label) = _categories[i];

          // ✅ Fix logic selected
          final bool selected = value == 'all'
              ? currentCategory == null
              : currentCategory == value;

          return GestureDetector(
            onTap: () {
              ref.read(restaurantFilterProvider.notifier).state =
                  RestaurantFilter(
                    // ✅ "all" → category = null, còn lại set bình thường
                    category: value == 'all' ? null : value,
                    radiusKm: filter.radiusKm,
                  );
            },
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.primary
                        : AppColors.surfaceVariant,
                    shape: BoxShape.circle,
                    boxShadow: selected
                        ? [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      )
                    ]
                        : [],
                  ),
                  child: Center(
                    child: Text(emoji,
                        style: const TextStyle(fontSize: 24)),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}