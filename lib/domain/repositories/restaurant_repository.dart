import '../entities/restaurant.dart';

abstract class RestaurantRepository {
  // Lấy quán gần vị trí
  Future<List<Restaurant>> getNearbyRestaurants({
    required double lat,
    required double lng,
    double radiusKm = 5.0,
    String? category,
  });

  // Trending trong bán kính 5km
  Future<List<Restaurant>> getTrendingRestaurants({
    required double lat,
    required double lng,
  });

  // Flash sale
  Future<List<FeaturedDish>> getFlashSaleDishes({
    required double lat,
    required double lng,
  });

  // Chi tiết quán
  Future<Restaurant?> getRestaurantById(String id);

  // Tìm kiếm
  Future<List<Restaurant>> searchRestaurants(String query);

  // Admin CRUD
  Future<String> addRestaurant(Restaurant restaurant);
  Future<void> updateRestaurant(Restaurant restaurant);
  Future<void> deleteRestaurant(String id);

  // Món ăn
  Future<void> addDish(String restaurantId, FeaturedDish dish);
  Future<void> updateDish(String restaurantId, FeaturedDish dish);
  Future<void> deleteDish(String restaurantId, String dishId);
  Future<void> toggleFlashSale(
      String restaurantId, String dishId, bool isFlashSale);

  // Tăng view count
  Future<void> incrementViewCount(String restaurantId);

  // Stream real-time
  Stream<List<Restaurant>> watchRestaurants();

  // Reviews
  Future<void> addReview(
      String restaurantId,
      Map<String, dynamic> review,
      );

  Stream<List<Map<String, dynamic>>> watchReviews(
      String restaurantId,
      );

  Future<void> updateReview(
      String reviewId,
      Map<String, dynamic> data,
      );

  Future<void> deleteReview(String reviewId);
  Future<void> trackEvent(String restaurantId, String type);
  Future<List<Restaurant>> getRecommendations({
    required double lat,
    required double lng,
  });


}