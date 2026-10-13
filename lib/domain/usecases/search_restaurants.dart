import '../entities/restaurant.dart';
import '../repositories/restaurant_repository.dart';

class SearchRestaurants {
  final RestaurantRepository repository;
  SearchRestaurants(this.repository);

  Future<List<Restaurant>> call(String query) =>
      repository.searchRestaurants(query);
}