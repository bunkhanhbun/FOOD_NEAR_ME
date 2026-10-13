import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../domain/entities/restaurant.dart';

class MapState {
  final Restaurant? selectedRestaurant;
  final List<LatLng> routePoints;
  final bool isLoadingRoute;

  const MapState({
    this.selectedRestaurant,
    this.routePoints = const [],
    this.isLoadingRoute = false,
  });

  MapState copyWith({
    Restaurant? selectedRestaurant,
    List<LatLng>? routePoints,
    bool? isLoadingRoute,
    bool clearSelection = false,
  }) =>
      MapState(
        selectedRestaurant: clearSelection
            ? null
            : selectedRestaurant ?? this.selectedRestaurant,
        routePoints: routePoints ?? this.routePoints,
        isLoadingRoute: isLoadingRoute ?? this.isLoadingRoute,
      );
}

class MapNotifier extends StateNotifier<MapState> {
  MapNotifier() : super(const MapState());

  void selectRestaurant(Restaurant restaurant) {
    state = state.copyWith(selectedRestaurant: restaurant);
  }

  void clearSelection() {
    state = state.copyWith(
      clearSelection: true,
      routePoints: [],
    );
  }

  Future<void> getRoute({
    required double fromLat,
    required double fromLng,
    required double toLat,
    required double toLng,
  }) async {
    state = state.copyWith(isLoadingRoute: true);
    try {
      // Dùng OSRM API miễn phí
      final points = await _fetchOSRMRoute(
        fromLat, fromLng, toLat, toLng,
      );
      state = state.copyWith(
        routePoints: points,
        isLoadingRoute: false,
      );
    } catch (e) {
      state = state.copyWith(isLoadingRoute: false);
    }
  }

  Future<List<LatLng>> _fetchOSRMRoute(
      double fromLat, double fromLng,
      double toLat, double toLng,
      ) async {
    // OSRM public API
    final url =
        'https://router.project-osrm.org/route/v1/driving/'
        '$fromLng,$fromLat;$toLng,$toLat'
        '?overview=full&geometries=geojson';

    try {
      final uri = Uri.parse(url);
      // Dùng http package hoặc dio
      // Đơn giản hoá: trả về đường thẳng
      return [
        LatLng(fromLat, fromLng),
        LatLng(toLat, toLng),
      ];
    } catch (e) {
      return [];
    }
  }
}

final mapProvider =
StateNotifierProvider<MapNotifier, MapState>(
        (_) => MapNotifier());