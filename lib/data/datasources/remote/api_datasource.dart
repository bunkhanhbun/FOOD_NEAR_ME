import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/constants/api_config.dart';
import '../../models/restaurant_model.dart';
import '../../../domain/entities/chat_message.dart';

class ApiDataSource {
  final Dio _dio;

  ApiDataSource({String? baseUrl})
      : _dio = Dio(BaseOptions(
    baseUrl: baseUrl ?? ApiConfig.baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
  )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await FirebaseAuth.instance.currentUser?.getIdToken();
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
    ));
  }

  RestaurantModel _parse(dynamic json) {
    final map = Map<String, dynamic>.from(json as Map);
    final model = RestaurantModel.fromFirestore(map, map['id'] as String);
    final distance = (map['distance_km'] as num?)?.toDouble();
    if (distance != null) model.distanceKm = distance;
    return model;
  }

  Future<List<RestaurantModel>> getNearby({
    required double lat,
    required double lng,
    double radiusKm = 5.0,
    String? category,
  }) async {
    final res = await _dio.get('/restaurants/nearby', queryParameters: {
      'lat': lat,
      'lng': lng,
      'radius_km': radiusKm,
      if (category != null && category != 'all') 'category': category,
    });
    return (res.data as List).map(_parse).toList();
  }

  Future<List<RestaurantModel>> getTrending({
    required double lat,
    required double lng,
    double radiusKm = 5.0,
  }) async {
    final res = await _dio.get('/restaurants/trending', queryParameters: {
      'lat': lat,
      'lng': lng,
      'radius_km': radiusKm,
    });
    return (res.data as List).map(_parse).toList();
  }

  Future<List<RestaurantModel>> search(String query) async {
    final res = await _dio
        .get('/restaurants/search', queryParameters: {'q': query});
    return (res.data as List).map(_parse).toList();
  }

  Future<RestaurantModel?> getById(String id) async {
    try {
      final res = await _dio.get('/restaurants/$id');
      return _parse(res.data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> trackEvent(String restaurantId, String type) async {
    try {
      await _dio.post('/events',
          data: {'restaurant_id': restaurantId, 'type': type});
    } catch (_) {
      // Ghi hành vi chỉ là phụ, lỗi mạng không được làm hỏng app.
    }
  }

  Future<List<RestaurantModel>> getRecommendations({
    required double lat,
    required double lng,
    double radiusKm = 20,
  }) async {
    final res = await _dio.get('/recommendations', queryParameters: {
      'lat': lat,
      'lng': lng,
      'radius_km': radiusKm,
    });
    return (res.data as List).map((json) {
      final map = Map<String, dynamic>.from(json as Map);
      final model = _parse(map);
      model.score = (map['score'] as num?)?.toDouble();
      model.reasons = List<String>.from(map['reasons'] as List? ?? []);
      return model;
    }).toList();
  }

  Future<String> uploadReviewImage(String filePath, String fileName) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: fileName),
    });
    final res = await _dio.post(
      '/api/uploads/review-image',
      data: formData,
      options: Options(receiveTimeout: const Duration(seconds: 25)),
    );
    return res.data['url'] as String;
  }

  Future<String> uploadImage(
      String filePath,
      String fileName, {
        String folder = 'restaurants',
      }) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath, filename: fileName),
      'folder': folder,
    });
    final res = await _dio.post(
      '/api/uploads/image',
      data: formData,
      options: Options(receiveTimeout: const Duration(seconds: 25)),
    );
    return res.data['url'] as String;
  }

  Future<
      ({
      String reply,
      List<RestaurantModel> restaurants,
      List<ChatDish> dishes
      })> chat({
    required String message,
    required double lat,
    required double lng,
    required List history,
  }) async {
    final res = await _dio.post(
      '/chat',
      data: {
        'message': message,
        'lat': lat,
        'lng': lng,
        'history': history,
      },
      options: Options(receiveTimeout: const Duration(seconds: 40)),
    );
    final map = Map<String, dynamic>.from(res.data as Map);
    return (
    reply: map['reply'] as String? ?? '',
    restaurants: (map['restaurants'] as List? ?? []).map(_parse).toList(),
    dishes: (map['dishes'] as List? ?? []).map(_parseDish).toList(),
    );
  }

  ChatDish _parseDish(dynamic json) {
    final m = Map<String, dynamic>.from(json as Map);
    return ChatDish(
      restaurantId: m['restaurant_id'] as String? ?? '',
      restaurantName: m['restaurant_name'] as String? ?? '',
      name: m['name'] as String? ?? '',
      price: (m['price'] as num?)?.toDouble() ?? 0,
      originalPrice: (m['original_price'] as num?)?.toDouble(),
      isFlashSale: m['is_flash_sale'] as bool? ?? false,
      imageUrl: m['image_url'] as String?,
      distanceKm: (m['distance_km'] as num?)?.toDouble(),
    );
  }
}