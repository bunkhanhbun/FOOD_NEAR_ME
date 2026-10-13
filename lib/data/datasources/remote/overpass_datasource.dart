import 'package:dio/dio.dart';
import '../../models/restaurant_model.dart';

class OverpassDataSource {
  final Dio _dio;

  OverpassDataSource()
      : _dio = Dio(BaseOptions(
    baseUrl: 'https://overpass-api.de/api',
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
  ));

  /// Lấy quán ăn xung quanh vị trí
  Future<List<RestaurantModel>> getNearbyRestaurants({
    required double lat,
    required double lng,
    double radiusMeters = 2000,
  }) async {
    final query = '''
[out:json][timeout:25];
(
  node["amenity"="restaurant"](around:$radiusMeters,$lat,$lng);
  node["amenity"="cafe"](around:$radiusMeters,$lat,$lng);
  node["amenity"="fast_food"](around:$radiusMeters,$lat,$lng);
  node["amenity"="food_court"](around:$radiusMeters,$lat,$lng);
);
out body;
''';

    try {
      final response = await _dio.post(
        '/interpreter',
        data: query,
        options: Options(
          contentType: 'application/x-www-form-urlencoded',
        ),
      );

      final elements =
          (response.data['elements'] as List<dynamic>?) ?? [];

      return elements
          .where((e) =>
      e['lat'] != null &&
          e['lon'] != null &&
          (e['tags']?['name'] != null))
          .map((e) => RestaurantModel.fromOverpass(
          Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Tìm kiếm quán ăn theo tên
  Future<List<RestaurantModel>> searchNearby({
    required String query,
    required double lat,
    required double lng,
    double radiusMeters = 5000,
  }) async {
    final overpassQuery = '''
[out:json][timeout:25];
(
  node["amenity"~"restaurant|cafe|fast_food"]
    ["name"~"$query",i]
    (around:$radiusMeters,$lat,$lng);
);
out body;
''';

    try {
      final response = await _dio.post(
        '/interpreter',
        data: overpassQuery,
        options: Options(
          contentType: 'application/x-www-form-urlencoded',
        ),
      );

      final elements =
          (response.data['elements'] as List<dynamic>?) ?? [];

      return elements
          .where((e) => e['lat'] != null && e['lon'] != null)
          .map((e) => RestaurantModel.fromOverpass(
          Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      return [];
    }
  }
}