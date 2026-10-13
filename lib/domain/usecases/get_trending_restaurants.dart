import '../entities/restaurant.dart';
import '../repositories/restaurant_repository.dart';
import '../../core/utils/location_utils.dart';

class GetTrendingRestaurants {
  final RestaurantRepository repository;
  GetTrendingRestaurants(this.repository);

  Future<List<Restaurant>> call({
    required double lat,
    required double lng,
  }) async {
    final restaurants = await repository.getTrendingRestaurants(
      lat: lat,
      lng: lng,
    );

    for (final r in restaurants) {
      r.distanceKm = LocationUtils.calculateDistance(
        lat, lng, r.lat, r.lng,
      );
    }

    return restaurants;
  }
}