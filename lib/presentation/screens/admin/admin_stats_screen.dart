import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/extensions.dart';
import 'admin_dashboard_screen.dart';

class AdminStatsScreen extends ConsumerWidget {
  const AdminStatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminStatsProvider);
    final restaurantsAsync = ref.watch(adminRestaurantsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Thống kê dữ liệu')),
      body: restaurantsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi: $e')),
        data: (restaurants) {
          final totalViews =
          restaurants.fold<int>(0, (sum, r) => sum + r.viewCount);
          final totalDishes = restaurants.fold<int>(
              0, (sum, r) => sum + r.featuredDishes.length);
          final top5 = restaurants
              .sorted((a, b) => b.viewCount.compareTo(a.viewCount))
              .take(5)
              .toList();

          final maxViews = top5.isEmpty
              ? 1
              : top5
              .map((r) => r.viewCount)
              .reduce((a, b) => a > b ? a : b)
              .clamp(1, 1 << 30);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Tổng quan
              Row(
                children: [
                  Expanded(
                    child: _MiniMetric(
                      label: 'Người dùng',
                      value: '${statsAsync.valueOrNull?.users ?? '--'}',
                      icon: Icons.people_rounded,
                      color: AppColors.secondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniMetric(
                      label: 'Tổng lượt xem',
                      value: '$totalViews',
                      icon: Icons.visibility_rounded,
                      color: const Color(0xFF6366F1),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MiniMetric(
                      label: 'Tổng món ăn',
                      value: '$totalDishes',
                      icon: Icons.fastfood_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Biểu đồ Top 5 (tên quán đầy đủ + thứ hạng, không trùng mục dưới)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '📊 Top 5 quán được xem nhiều nhất',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (top5.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: Text('Chưa có dữ liệu lượt xem')),
                      )
                    else
                      ...top5.asMap().entries.map((entry) {
                        final index = entry.key;
                        final rank = index + 1;
                        final item = entry.value;
                        final ratio =
                        (item.viewCount / maxViews).clamp(0.0, 1.0);
                        final barColor = rank == 1
                            ? AppColors.primary
                            : AppColors.primary.withOpacity(0.75);

                        return Padding(
                          padding: EdgeInsets.only(
                              bottom: index == top5.length - 1 ? 0 : 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: rank == 1
                                          ? AppColors.accent.withOpacity(0.2)
                                          : AppColors.primary.withOpacity(0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '#$rank',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: rank == 1
                                            ? const Color(0xFFB45309)
                                            : AppColors.primary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${item.viewCount} lượt xem',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: barColor,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final fullWidth = constraints.maxWidth;
                                  final fillWidth = item.viewCount == 0
                                      ? 0.0
                                      : fullWidth * ratio;

                                  return SizedBox(
                                    height: 14,
                                    child: Stack(
                                      children: [
                                        Container(
                                          width: fullWidth,
                                          height: 14,
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceVariant
                                                .withOpacity(0.55),
                                            borderRadius:
                                            BorderRadius.circular(7),
                                          ),
                                        ),
                                        if (fillWidth > 0)
                                          Container(
                                            width: fillWidth,
                                            height: 14,
                                            decoration: BoxDecoration(
                                              color: barColor,
                                              borderRadius:
                                              BorderRadius.circular(7),
                                            ),
                                          ),
                                        IgnorePointer(
                                          child: Opacity(
                                            opacity: 0,
                                            child: BarChart(
                                              BarChartData(
                                                maxY: maxViews.toDouble(),
                                                barGroups: [
                                                  BarChartGroupData(
                                                    x: index,
                                                    barRods: [
                                                      BarChartRodData(
                                                        toY: item.viewCount
                                                            .toDouble(),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _MiniMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}