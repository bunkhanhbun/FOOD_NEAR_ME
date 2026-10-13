import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../domain/entities/restaurant.dart';
import 'package:food_near_me/presentation/providers/auth_provider.dart';
import 'package:food_near_me/presentation/providers/restaurant_provider.dart';
import '../../../core/utils/extensions.dart';

// ✅ Real-time stream
final adminRestaurantsProvider = StreamProvider<List<Restaurant>>(
        (ref) => ref.read(restaurantRepositoryProvider).watchRestaurants());

// ✅ Stats dùng stream để real-time
final adminStatsProvider = StreamProvider((ref) async* {
  yield* ref.watch(adminRestaurantsProvider.stream).asyncMap(
        (restaurants) async {
      final firebase = ref.read(firebaseDataSourceProvider);
      final users = await firebase.getTotalUsers();
      return (
      users: users,
      restaurants: restaurants.length,
      top5: restaurants
          .sorted((a, b) => b.viewCount.compareTo(a.viewCount))
          .take(5)
          .toList(),
      );
    },
  );
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync       = ref.watch(adminStatsProvider);
    final restaurantsAsync = ref.watch(adminRestaurantsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push('/admin/add-restaurant'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Stats Cards ──────────────────────
          statsAsync.when(
            data: (stats) => Row(
              children: [
                Expanded(
                  child: _StatCard(
                    title: 'Người dùng',
                    value: '${stats.users}',
                    icon: Icons.people_rounded,
                    color: AppColors.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    title: 'Quán ăn',
                    value: '${stats.restaurants}',
                    icon: Icons.restaurant_rounded,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            loading: () => const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator())),
            error: (e, _) => Text('Lỗi: $e'),
          ),

          const SizedBox(height: 20),

          // ── Top 5 Chart ──────────────────────
          statsAsync.when(
            data: (stats) => stats.top5.isEmpty
                ? const SizedBox()
                : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('📊 Top 5 quán được xem nhiều',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 200,
                  child: BarChart(BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: (stats.top5
                        .map((r) =>
                        r.viewCount.toDouble())
                        .reduce(
                            (a, b) => a > b ? a : b) +
                        10)
                        .toDouble(),
                    barGroups: stats.top5
                        .asMap()
                        .entries
                        .map((e) => BarChartGroupData(
                      x: e.key,
                      barRods: [
                        BarChartRodData(
                          toY: e.value.viewCount
                              .toDouble(),
                          color: AppColors.primary,
                          width: 20,
                          borderRadius:
                          BorderRadius.circular(4),
                        ),
                      ],
                    ))
                        .toList(),
                    titlesData: FlTitlesData(
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (v, _) => Padding(
                            padding:
                            const EdgeInsets.only(top: 4),
                            child: Text(
                              stats.top5[v.toInt()].name
                                  .split(' ')
                                  .first,
                              style: const TextStyle(
                                  fontSize: 10),
                            ),
                          ),
                        ),
                      ),
                      leftTitles: const AxisTitles(
                          sideTitles:
                          SideTitles(showTitles: false)),
                      topTitles: const AxisTitles(
                          sideTitles:
                          SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(
                          sideTitles:
                          SideTitles(showTitles: false)),
                    ),
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                  )),
                ),
              ],
            ),
            loading: () => const SizedBox(),
            error: (_, __) => const SizedBox(),
          ),

          const SizedBox(height: 20),

          // ── Restaurant List ──────────────────
          const Text('Danh sách quán ăn',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),

          restaurantsAsync.when(
            data: (restaurants) => restaurants.isEmpty
                ? const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Text(
                  'Chưa có quán ăn\nNhấn + để thêm',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: AppColors.textSecondary),
                ),
              ),
            )
                : Column(
              children: restaurants
                  .map((r) => _RestaurantTile(restaurant: r))
                  .toList(),
            ),
            loading: () => const Center(
                child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Lỗi: $e')),
          ),
        ],
      ),
    );
  }
}

class _RestaurantTile extends ConsumerWidget {
  final Restaurant restaurant;
  const _RestaurantTile({required this.restaurant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: ListTile(
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: restaurant.imageUrl != null
              ? ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              restaurant.imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const Icon(
                  Icons.restaurant_rounded,
                  color: AppColors.primary),
            ),
          )
              : const Icon(Icons.restaurant_rounded,
              color: AppColors.primary),
        ),
        title: Text(restaurant.name,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          '${restaurant.viewCount} lượt xem • ${restaurant.category}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Sửa
            IconButton(
              icon: const Icon(Icons.edit_rounded,
                  size: 20, color: AppColors.secondary),
              onPressed: () => context
                  .push('/admin/edit-restaurant/${restaurant.id}'),
            ),
            // Món ăn
            IconButton(
              icon: const Icon(Icons.restaurant_menu_rounded,
                  size: 20, color: AppColors.primary),
              onPressed: () =>
                  context.push('/admin/dishes/${restaurant.id}'),
            ),
            // ✅ Xóa quán
            IconButton(
              icon: const Icon(Icons.delete_rounded,
                  size: 20, color: AppColors.error),
              onPressed: () =>
                  _confirmDelete(context, ref, restaurant),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(
      BuildContext context, WidgetRef ref, Restaurant r) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Xóa quán ăn'),
        content: Text(
            'Bạn có chắc muốn xóa quán "${r.name}" không?'),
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
                  .deleteRestaurant(r.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('✅ Đã xóa quán'),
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

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(height: 8),
          Text(value,
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: color)),
          Text(title,
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 12)),
        ],
      ),
    );
  }
}