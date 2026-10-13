import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/restaurant_card.dart';
import '../../providers/auth_provider.dart';
import '../../../domain/entities/restaurant.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favIds = ref.watch(favoriteRestaurantIdsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('❤️ Quán yêu thích')),
      body: favIds.isEmpty
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('💔', style: TextStyle(fontSize: 64)),
            SizedBox(height: 16),
            Text('Chưa có quán yêu thích',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            Text('Nhấn ❤️ trên quán để thêm vào đây',
                style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      )
          : FutureBuilder<List>(
        future: Future.wait(favIds.map((id) => ref
            .read(restaurantRepositoryProvider)
            .getRestaurantById(id))),
        builder: (ctx, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator());
          }
          final restaurants =
              snap.data?.whereType<Restaurant>().toList() ?? [];
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: restaurants.length,
            separatorBuilder: (_, __) =>
            const SizedBox(height: 12),
            itemBuilder: (_, i) => RestaurantCard(
              restaurant: restaurants[i],
              isHorizontal: false,
            ),
          );
        },
      ),
    );
  }
}