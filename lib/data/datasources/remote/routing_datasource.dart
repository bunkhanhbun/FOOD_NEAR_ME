import 'dart:async';
import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/utils/location_utils.dart';

class RouteResult {
  final List<LatLng> points;
  final double distanceKm;
  final int minutes;

  /// true = đường chim bay (OSRM không phản hồi được)
  final bool isApproximate;

  const RouteResult({
    required this.points,
    required this.distanceKm,
    required this.minutes,
    this.isApproximate = false,
  });
}

/// Tính đường đi thật bằng OSRM, có nhớ kết quả để mọi màn hình dùng chung một số liệu.
class RoutingDataSource {
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 6),
    receiveTimeout: const Duration(seconds: 8),
    sendTimeout: const Duration(seconds: 6),
    headers: {
      'User-Agent': 'FoodNearMe/1.0 (Flutter)',
    },
  ));

  final Map<String, RouteResult> _cache = {};
  final Map<String, Future<RouteResult>> _pending = {};

  // Cache riêng cho khoảng cách (km) của các thẻ quán – nhẹ hơn route đầy đủ
  final Map<String, double> _distCache = {};
  final Map<String, Future<double?>> _distPending = {};

  static const int _maxConcurrent = 2;
  int _activeCount = 0;
  final List<Completer<void>> _waiters = [];

  Future<void> _acquireSlot() async {
    if (_activeCount < _maxConcurrent) {
      _activeCount++;
      return;
    }
    final completer = Completer<void>();
    _waiters.add(completer);
    await completer.future;
  }

  void _releaseSlot() {
    if (_waiters.isNotEmpty) {
      final next = _waiters.removeAt(0);
      next.complete();
    } else if (_activeCount > 0) {
      _activeCount--;
    }
  }

  // Làm tròn tọa độ để GPS nhích nhẹ vẫn dùng lại được kết quả cũ
  String _key(double fromLat, double fromLng, double toLat, double toLng) =>
      '${fromLat.toStringAsFixed(4)},${fromLng.toStringAsFixed(4)}'
          '>${toLat.toStringAsFixed(5)},${toLng.toStringAsFixed(5)}';

  Future<RouteResult> route({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) {
    final key = _key(fromLat, fromLng, toLat, toLng);

    final cached = _cache[key];
    if (cached != null) return Future.value(cached);

    // Hai nơi cùng hỏi một đường đi cùng lúc thì chỉ gọi mạng một lần
    return _pending[key] ??= _load(key, fromLat, fromLng, toLat, toLng)
        .whenComplete(() {
      _pending.remove(key);
    });
  }

  Future<RouteResult> _load(
      String key,
      double fromLat,
      double fromLng,
      double toLat,
      double toLng,
      ) async {
    await _acquireSlot();
    try {
      final result = await _fetchOsrm(fromLat, fromLng, toLat, toLng)
          .timeout(const Duration(seconds: 8));
      _cache[key] = result;
      return result;
    } catch (_) {
      // OSRM lỗi hoặc không có mạng: dùng đường thẳng, không nhớ để lần sau thử lại
      return _straightLine(fromLat, fromLng, toLat, toLng);
    } finally {
      _releaseSlot();
    }
  }

  /// Khoảng cách đường đi thật (km) từ A tới B, dùng cho các thẻ quán ở trang chủ.
  /// - Dùng lại kết quả nếu bản đồ đã tính tuyến này (cùng một số liệu).
  /// - Tự thử lại tối đa 3 lần khi OSRM chậm/quá tải.
  /// - Thất bại hẳn thì trả về null (KHÔNG trả đường chim bay như một kết quả "thật").
  Future<double?> roadDistanceKm({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) {
    final key = _key(fromLat, fromLng, toLat, toLng);

    final cachedRoute = _cache[key];
    if (cachedRoute != null) return Future.value(cachedRoute.distanceKm);

    final cachedDist = _distCache[key];
    if (cachedDist != null) return Future.value(cachedDist);

    return _distPending[key] ??=
        _loadDistance(key, fromLat, fromLng, toLat, toLng)
            .whenComplete(() {
          _distPending.remove(key);
        });
  }

  Future<double?> _loadDistance(
      String key,
      double fromLat,
      double fromLng,
      double toLat,
      double toLng,
      ) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      await _acquireSlot();
      try {
        final km = await _fetchOsrmDistance(fromLat, fromLng, toLat, toLng)
            .timeout(const Duration(seconds: 8));
        _distCache[key] = km;
        return km;
      } catch (_) {
        // thử lại sau một nhịp ngắn
      } finally {
        _releaseSlot();
      }
      await Future<void>.delayed(Duration(milliseconds: 700 * (attempt + 1)));
    }
    return null;
  }

  Future<double> _fetchOsrmDistance(
      double fromLat,
      double fromLng,
      double toLat,
      double toLng,
      ) async {
    final res = await _dio.get(
      'https://router.project-osrm.org/route/v1/driving/'
          '$fromLng,$fromLat;$toLng,$toLat',
      queryParameters: {'overview': 'false'},
    );
    final routes = res.data['routes'] as List?;
    if (routes == null || routes.isEmpty) {
      throw StateError('No OSRM route found');
    }
    return ((routes.first as Map)['distance'] as num).toDouble() / 1000;
  }

  Future<RouteResult> _fetchOsrm(
      double fromLat,
      double fromLng,
      double toLat,
      double toLng,
      ) async {
    final res = await _dio.get(
      'https://router.project-osrm.org/route/v1/driving/'
          '$fromLng,$fromLat;$toLng,$toLat',
      queryParameters: {'overview': 'full', 'geometries': 'geojson'},
    );
    final routes = res.data['routes'] as List?;
    if (routes == null || routes.isEmpty) {
      throw StateError('No OSRM route found');
    }
    final route = routes.first as Map;
    final coords = route['geometry']['coordinates'] as List;
    final points = coords
        .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
        .toList();
    return RouteResult(
      points: points,
      distanceKm: (route['distance'] as num).toDouble() / 1000,
      minutes: ((route['duration'] as num).toDouble() / 60).ceil(),
    );
  }

  RouteResult _straightLine(
      double fromLat,
      double fromLng,
      double toLat,
      double toLng,
      ) {
    final km = LocationUtils.calculateDistance(fromLat, fromLng, toLat, toLng);
    return RouteResult(
      points: [LatLng(fromLat, fromLng), LatLng(toLat, toLng)],
      distanceKm: km,
      minutes: LocationUtils.estimateDrivingMinutes(km),
      isApproximate: true,
    );
  }
}