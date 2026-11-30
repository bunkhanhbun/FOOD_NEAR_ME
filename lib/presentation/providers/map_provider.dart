import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../core/utils/location_utils.dart';
import '../../domain/entities/restaurant.dart';

class MapState {
  final Restaurant? selectedRestaurant;
  final List<LatLng> routePoints;
  final double? routeDistanceKm;
  final int? routeMinutes;
  final bool isLoadingRoute;

  const MapState({
    this.selectedRestaurant,
    this.routePoints = const [],
    this.routeDistanceKm,
    this.routeMinutes,
    this.isLoadingRoute = false,
  });

  MapState copyWith({
    Restaurant? selectedRestaurant,
    List<LatLng>? routePoints,
    double? routeDistanceKm,
    int? routeMinutes,
    bool? isLoadingRoute,
    bool clearSelection = false,
    bool clearRoute = false,
  }) =>
      MapState(
        selectedRestaurant: clearSelection
            ? null
            : selectedRestaurant ?? this.selectedRestaurant,
        routePoints: clearRoute ? const [] : routePoints ?? this.routePoints,
        routeDistanceKm:
        clearRoute ? null : routeDistanceKm ?? this.routeDistanceKm,
        routeMinutes: clearRoute ? null : routeMinutes ?? this.routeMinutes,
        isLoadingRoute: isLoadingRoute ?? this.isLoadingRoute,
      );
}

class _Route {
  final List<LatLng> points;
  final double distanceKm;
  final int minutes;
  const _Route(this.points, this.distanceKm, this.minutes);
}

class MapNotifier extends StateNotifier<MapState> {
  MapNotifier() : super(const MapState());

  final _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 10),
  ));

  void selectRestaurant(Restaurant restaurant) {
    state = state.copyWith(selectedRestaurant: restaurant, clearRoute: true);
  }

  void clearSelection() {
    state = state.copyWith(
      clearSelection: true,
      clearRoute: true,
      isLoadingRoute: false,
    );
  }

  Future<void> getRoute({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) async {
    final targetId = state.selectedRestaurant?.id;
    state = state.copyWith(isLoadingRoute: true, clearRoute: true);

    _Route route;
    try {
      route = await _fetchOsrm(fromLat, fromLng, toLat, toLng);
    } catch (_) {
      // OSRM lỗi hoặc không có mạng: vẽ đường thẳng để tính năng không hỏng
      route = _straightLine(fromLat, fromLng, toLat, toLng);
    }

    // Người dùng đã chọn quán khác (hoặc bỏ chọn) trong lúc chờ -> bỏ kết quả cũ
    if (state.selectedRestaurant?.id != targetId) return;

    state = state.copyWith(
      routePoints: route.points,
      routeDistanceKm: route.distanceKm,
      routeMinutes: route.minutes,
      isLoadingRoute: false,
    );
  }

  Future<_Route> _fetchOsrm(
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
    final route = (res.data['routes'] as List).first as Map;
    final coords = route['geometry']['coordinates'] as List;
    final points = coords
        .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
        .toList();
    return _Route(
      points,
      (route['distance'] as num).toDouble() / 1000,
      ((route['duration'] as num).toDouble() / 60).ceil(),
    );
  }

  _Route _straightLine(
      double fromLat,
      double fromLng,
      double toLat,
      double toLng,
      ) {
    final km = LocationUtils.calculateDistance(fromLat, fromLng, toLat, toLng);
    return _Route(
      [LatLng(fromLat, fromLng), LatLng(toLat, toLng)],
      km,
      LocationUtils.estimateDrivingMinutes(km),
    );
  }
}

final mapProvider = StateNotifierProvider<MapNotifier, MapState>(
      (_) => MapNotifier(),
);