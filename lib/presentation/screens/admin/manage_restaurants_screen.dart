import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/restaurant_provider.dart';
import 'admin_dashboard_screen.dart';
import '../../providers/auth_provider.dart';
class ManageRestaurantsScreen extends ConsumerStatefulWidget {
  const ManageRestaurantsScreen({super.key});

  @override
  ConsumerState<ManageRestaurantsScreen> createState() =>
      _ManageRestaurantsScreenState();
}

class _ManageRestaurantsScreenState
    extends ConsumerState<ManageRestaurantsScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _selectedCategory = 'all';

  static const _categories = [
    ('all', 'Tất cả'),
    ('com', '🍚 Cơm'),
    ('bun', '🍜 Bún/Phở'),
    ('trasua', '🧋 Trà sữa'),
    ('anvat', '🍢 Ăn vặt'),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final restaurantsAsync = ref.watch(adminRestaurantsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Quản lý quán ăn'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () => context.push('/admin/add-restaurant'),
              icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
              label: const Text('Thêm quán'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/admin/add-restaurant'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Thêm quán mới'),
      ),
      body: Column(
        children: [
          // Thanh tìm kiếm quán ăn
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) =>
                  setState(() => _query = val.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên quán hoặc địa chỉ...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _query.isNotEmpty
                    ? IconButton(
                  icon: const Icon(Icons.clear_rounded),
                  onPressed: () {
                    _searchCtrl.clear();
                    setState(() => _query = '');
                  },
                )
                    : null,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.divider),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: AppColors.divider),
                ),
              ),
            ),
          ),

          // Bộ lọc danh mục nhanh
          SizedBox(
            height: 42,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final (val, label) = _categories[idx];
                final selected = _selectedCategory == val;
                return ChoiceChip(
                  label: Text(label),
                  selected: selected,
                  onSelected: (_) => setState(() => _selectedCategory = val),
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 8),

          // Danh sách quán đã lọc
          Expanded(
            child: restaurantsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Lỗi: $e')),
              data: (restaurants) {
                final filtered = restaurants.where((r) {
                  final matchCategory = _selectedCategory == 'all' ||
                      r.category == _selectedCategory;
                  final matchQuery = _query.isEmpty ||
                      r.name.toLowerCase().contains(_query) ||
                      r.address.toLowerCase().contains(_query);
                  return matchCategory && matchQuery;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _query.isEmpty
                            ? 'Chưa có quán ăn nào.\nNhấn "Thêm quán mới" để tạo.'
                            : 'Không tìm thấy quán ăn phù hợp với "$_query"',
                        textAlign: TextAlign.center,
                        style:
                        const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                  itemCount: filtered.length,
                  itemBuilder: (_, idx) =>
                      _AdminRestaurantCard(restaurant: filtered[idx]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminRestaurantCard extends ConsumerWidget {
  final Restaurant restaurant;
  const _AdminRestaurantCard({required this.restaurant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        leading: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: restaurant.imageUrl != null && restaurant.imageUrl!.isNotEmpty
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
              : const Icon(Icons.restaurant_rounded, color: AppColors.primary),
        ),
        title: Text(
          restaurant.name,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        subtitle: Text(
          '${restaurant.viewCount} lượt xem • ${restaurant.featuredDishes.length} món • ${restaurant.category}',
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Sửa quán',
              icon: const Icon(Icons.edit_rounded,
                  size: 20, color: AppColors.secondary),
              onPressed: () =>
                  context.push('/admin/edit-restaurant/${restaurant.id}'),
            ),
            IconButton(
              tooltip: 'Quản lý món ăn',
              icon: const Icon(Icons.restaurant_menu_rounded,
                  size: 20, color: AppColors.primary),
              onPressed: () => context.push('/admin/dishes/${restaurant.id}'),
            ),
            IconButton(
              tooltip: 'Xóa quán',
              icon: const Icon(Icons.delete_rounded,
                  size: 20, color: AppColors.error),
              onPressed: () => _confirmDelete(context, ref, restaurant),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref, Restaurant r) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Xóa quán ăn'),
        content: Text('Bạn có chắc muốn xóa quán "${r.name}" không?'),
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
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
  }
}