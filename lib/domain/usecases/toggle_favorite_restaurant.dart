import '../repositories/user_repository.dart';

class ToggleFavoriteRestaurant {
  final UserRepository repository;
  ToggleFavoriteRestaurant(this.repository);

  Future<void> call(String restaurantId, bool add) =>
      repository.toggleFavoriteRestaurant(restaurantId, add);
}