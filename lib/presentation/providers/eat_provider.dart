import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/location_utils.dart';
import '../../domain/entities/restaurant.dart';
import 'auth_provider.dart';
import 'location_provider.dart';

class EatItem {
  final FeaturedDish dish;
  final String restaurantId;
  final String restaurantName;
  final String category; // danh mục của quán
  final double? distanceKm;

  const EatItem({
    required this.dish,
    required this.restaurantId,
    required this.restaurantName,
    required this.category,
    this.distanceKm,
  });

  String get key => '$restaurantId~${dish.id}';
}

/// Món ăn của các quán đang mở cửa, kèm khoảng cách từ vị trí người dùng.
final eatCandidatesProvider = FutureProvider<List<EatItem>>((ref) async {
  final location = ref.watch(locationProvider);
  final restaurants =
  await ref.read(restaurantRepositoryProvider).watchRestaurants().first;

  final items = <EatItem>[];
  for (final r in restaurants) {
    if (!r.isOpen) continue;
    final km = location.hasLocation
        ? LocationUtils.calculateDistance(
        location.lat!, location.lng!, r.lat, r.lng)
        : null;
    for (final dish in r.featuredDishes) {
      items.add(EatItem(
        dish: dish,
        restaurantId: r.id,
        restaurantName: r.name,
        category: r.category,
        distanceKm: km,
      ));
    }
  }
  return items;
});