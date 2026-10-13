import '../entities/restaurant.dart';
import '../repositories/restaurant_repository.dart';
import '../../core/utils/location_utils.dart';

class GetNearbyRestaurants {
  final RestaurantRepository repository;
  GetNearbyRestaurants(this.repository);

  Future<List<Restaurant>> call({
    required double lat,
    required double lng,
    double radiusKm = 5.0,
    String? category,
  }) async {
    final restaurants = await repository.getNearbyRestaurants(
      lat: lat,
      lng: lng,
      radiusKm: radiusKm,
      category: category,
    );

    // Tính khoảng cách và sắp xếp từ gần đến xa
    for (final r in restaurants) {
      r.distanceKm = LocationUtils.calculateDistance(
        lat, lng, r.lat, r.lng,
      );
    }

    restaurants.sort((a, b) =>
        (a.distanceKm ?? 0).compareTo(b.distanceKm ?? 0));

    return restaurants;
  }
}