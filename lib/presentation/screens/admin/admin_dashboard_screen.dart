import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../domain/entities/restaurant.dart';
import 'package:food_near_me/presentation/providers/auth_provider.dart';
import 'package:food_near_me/presentation/providers/restaurant_provider.dart';
import '../profile/notifications_screen.dart';
import 'admin_stats_screen.dart';
import 'manage_restaurants_screen.dart';

// Real-time stream danh sách quán
final adminRestaurantsProvider = StreamProvider<List<Restaurant>>(
        (ref) => ref.read(restaurantRepositoryProvider).watchRestaurants());

// Real-time stream thống kê
final adminStatsProvider = StreamProvider((ref) async* {
  yield* ref.watch(adminRestaurantsProvider.stream).asyncMap(
        (restaurants) async {
      final firebase = ref.read(firebaseDataSourceProvider);
      final users = await firebase.getTotalUsers();
      return (
      users: users,
      restaurants: restaurants.length,
      );
    },
  );
});

class AdminDashboardScreen extends ConsumerWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(adminStatsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── 2 Thẻ tổng quan ──────────────────────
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
              height: 90,
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text('Lỗi: $e'),
          ),

          const SizedBox(height: 24),
          const Text(
            'Chức năng quản trị',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),

          // ── Nút 1: Quản lý quán ăn (có tìm kiếm + thêm mới) ──
          _DashboardActionCard(
            icon: Icons.storefront_rounded,
            color: AppColors.primary,
            title: 'Quản lý quán ăn',
            subtitle: 'Tìm kiếm, thêm mới, chỉnh sửa quán & thực đơn món',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ManageRestaurantsScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          // ── Nút 2: Thêm quán ăn mới nhanh ───────────
          _DashboardActionCard(
            icon: Icons.add_location_alt_rounded,
            color: AppColors.success,
            title: 'Thêm quán ăn mới',
            subtitle: 'Tạo quán mới và ghim tọa độ trực tiếp trên bản đồ',
            onTap: () => context.push('/admin/add-restaurant'),
          ),
          const SizedBox(height: 12),

          // ── Nút 3: Thống kê dữ liệu ──────────────
          _DashboardActionCard(
            icon: Icons.bar_chart_rounded,
            color: const Color(0xFF6366F1),
            title: 'Thống kê dữ liệu',
            subtitle: 'Biểu đồ Top 5 quán xem nhiều & tổng quan hệ thống',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const AdminStatsScreen(),
                ),
              );
            },
          ),
          const SizedBox(height: 12),

          // ── Nút 4: Gửi thông báo cho người dùng ────
          _DashboardActionCard(
            icon: Icons.campaign_rounded,
            color: AppColors.accent,
            title: 'Thông báo & Flash Sale',
            subtitle: 'Tạo thông báo lịch Flash Sale hoặc ưu đãi tới User',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const NotificationsScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DashboardActionCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _DashboardActionCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.025),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios_rounded,
                size: 16, color: AppColors.textHint),
          ],
        ),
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
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}