import '../../domain/entities/restaurant.dart';
import '../../domain/repositories/restaurant_repository.dart';
import '../datasources/remote/firebase_datasource.dart';
import '../datasources/remote/overpass_datasource.dart';
import '../datasources/local/hive_local_datasource.dart';
import '../models/restaurant_model.dart';
import '../../core/utils/location_utils.dart';
import '../datasources/remote/api_datasource.dart';

class RestaurantRepositoryImpl implements RestaurantRepository {
  final FirebaseDataSource _firebase;
  final ApiDataSource _api;
  final OverpassDataSource _overpass;
  final HiveLocalDataSource _local;

  RestaurantRepositoryImpl({
    required FirebaseDataSource firebase,
    required ApiDataSource api,
    required OverpassDataSource overpass,
    required HiveLocalDataSource local,
  })  : _firebase = firebase,
        _api = api,
        _overpass = overpass,
        _local = local;

  @override
  Future<List<Restaurant>> getNearbyRestaurants({
    required double lat,
    required double lng,
    double radiusKm = 5.0,
    String? category,
  }) async {
    // Khi radiusKm rất lớn, đây là chế độ "Tất cả" ở trang chủ:
    // lấy toàn bộ quán trong Firestore, không lọc mất quán theo khoảng cách.
    final bool showAllFirestoreRestaurants = radiusKm >= 9999.0;

    // 1. Lấy từ Firestore trước
    final firestoreResults = await _api.getNearby(
      lat: lat,
      lng: lng,
      radiusKm: radiusKm,
      category: category,
    );

    // 2. Chỉ gọi Overpass khi thật sự cần tìm quán gần theo bán kính nhỏ.
    // Không gọi Overpass với bán kính cực lớn vì API có thể trả thiếu/chậm/lỗi.
    final overpassResults = showAllFirestoreRestaurants
        ? <Restaurant>[]
        : await _overpass.getNearbyRestaurants(
      lat: lat,
      lng: lng,
      radiusMeters: radiusKm * 1000,
    );

    // 3. Merge kết quả, tránh trùng
    final Map<String, Restaurant> merged = {};
    for (final r in firestoreResults) {
      merged[r.id] = r;
    }
    for (final r in overpassResults) {
      if (!merged.containsKey(r.id)) {
        merged[r.id] = r;
      }
    }

    // 4. Filter theo category nếu có
    var results = merged.values.toList();
    if (category != null && category != 'all') {
      results = results.where((r) => r.category == category).toList();
    }

    // 5. Tính khoảng cách
    for (final r in results) {
      r.distanceKm = LocationUtils.calculateDistance(lat, lng, r.lat, r.lng);
    }

    // 6. Chỉ lọc bán kính khi KHÔNG phải chế độ "Tất cả".
    if (!showAllFirestoreRestaurants) {
      results = results.where((r) => (r.distanceKm ?? 0) <= radiusKm).toList();
    }

    // 7. Sắp xếp từ gần đến xa
    results.sort((a, b) => (a.distanceKm ?? 0).compareTo(b.distanceKm ?? 0));

    return results;
  }

  @override
  Future<List<Restaurant>> getTrendingRestaurants({
    required double lat,
    required double lng,
  }) =>
      _api.getTrending(lat: lat, lng: lng);

  @override
  Future<List<FeaturedDish>> getFlashSaleDishes({
    required double lat,
    required double lng,
  }) async {
    final restaurants = await getNearbyRestaurants(
        lat: lat, lng: lng, radiusKm: 5.0);
    final dishes = <FeaturedDish>[];
    for (final r in restaurants) {
      dishes.addAll(
        r.featuredDishes.where((d) => d.isFlashSaleActive),
      );
    }
    return dishes;
  }

  @override
  Future<Restaurant?> getRestaurantById(String id) async {
    final result = await _api.getById(id);

    if (result != null) {
      await _local.cacheRestaurant(id, result.toFirestore());
    }

    return result;
  }

  @override
  Future<List<Restaurant>> searchRestaurants(String query) async {
    await _local.addSearchHistory(query);
    final firestore = await _api.search(query);
    return firestore;
  }

  @override
  Stream<List<Restaurant>> watchRestaurants() =>
      _firebase.watchRestaurants();

  @override
  Future<String> addRestaurant(Restaurant restaurant) =>
      _firebase.addRestaurant(restaurant as RestaurantModel);

  @override
  Future<void> updateRestaurant(Restaurant restaurant) =>
      _firebase.updateRestaurant(restaurant as RestaurantModel);

  @override
  Future<void> deleteRestaurant(String id) =>
      _firebase.deleteRestaurant(id);

  @override
  Future<void> addDish(
      String restaurantId, FeaturedDish dish) async {
    final model = FeaturedDishModel.fromEntity(dish);
    await _firebase.addDish(restaurantId, model.toMap());
  }

  @override
  Future<void> updateDish(
      String restaurantId, FeaturedDish dish) async {
    final model = FeaturedDishModel.fromEntity(dish);
    await _firebase.updateDish(restaurantId, model.toMap());
  }

  @override
  Future<void> deleteDish(
      String restaurantId, String dishId) =>
      _firebase.deleteDish(restaurantId, dishId);

  @override
  Future<void> toggleFlashSale(String restaurantId,
      String dishId, bool isFlashSale) =>
      _firebase.toggleFlashSale(restaurantId, dishId, isFlashSale);

  @override
  Future<void> incrementViewCount(String restaurantId) =>
      _firebase.incrementViewCount(restaurantId);

  @override
  Future<void> addReview(
      String restaurantId, Map<String, dynamic> review) =>
      _firebase.addReview(restaurantId, review);

  @override
  Stream<List<Map<String, dynamic>>> watchReviews(
      String restaurantId) =>
      _firebase.watchReviews(restaurantId);

  @override
  Future<void> updateReview(
      String reviewId,
      Map<String, dynamic> data,
      ) =>
      _firebase.updateReview(reviewId, data);

  @override
  Future<void> deleteReview(String reviewId) =>
      _firebase.deleteReview(reviewId);

  @override
  Future<void> trackEvent(String restaurantId, String type) =>
      _api.trackEvent(restaurantId, type);
  @override
  Future<List<Restaurant>> getRecommendations({
    required double lat,
    required double lng,
  }) =>
      _api.getRecommendations(lat: lat, lng: lng);
}
