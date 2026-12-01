import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import '../../core/utils/location_utils.dart';
import '../../data/datasources/remote/routing_datasource.dart';
import '../../domain/entities/restaurant.dart';
import 'location_provider.dart';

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

class MapNotifier extends StateNotifier<MapState> {
  final RoutingDataSource _routing;

  MapNotifier(this._routing) : super(const MapState());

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

    try {
      final route = await _routing.route(
        fromLat: fromLat,
        fromLng: fromLng,
        toLat: toLat,
        toLng: toLng,
      );

      if (state.selectedRestaurant?.id != targetId) return;

      state = state.copyWith(
        routePoints: route.points,
        routeDistanceKm: route.distanceKm,
        routeMinutes: route.minutes,
        isLoadingRoute: false,
      );
    } catch (_) {
      if (state.selectedRestaurant?.id != targetId) return;
      final km =
      LocationUtils.calculateDistance(fromLat, fromLng, toLat, toLng);
      state = state.copyWith(
        routePoints: [LatLng(fromLat, fromLng), LatLng(toLat, toLng)],
        routeDistanceKm: km,
        routeMinutes: LocationUtils.estimateDrivingMinutes(km),
        isLoadingRoute: false,
      );
    }
  }
}

final routingDataSourceProvider =
Provider<RoutingDataSource>((_) => RoutingDataSource());

final mapProvider = StateNotifierProvider<MapNotifier, MapState>(
      (ref) => MapNotifier(ref.read(routingDataSourceProvider)),
);

final _stableOriginProvider = Provider<({double lat, double lng})?>((ref) {
  final loc = ref.watch(locationProvider);
  if (!loc.hasLocation) return null;
  return (
  lat: double.parse(loc.lat!.toStringAsFixed(4)),
  lng: double.parse(loc.lng!.toStringAsFixed(4)),
  );
});

/// Nguồn khoảng cách đường đi thật duy nhất từ vị trí hiện tại tới đích.
final routeToProvider =
FutureProvider.family<RouteResult, ({double toLat, double toLng})>(
      (ref, dest) async {
    final origin = ref.watch(_stableOriginProvider);
    if (origin == null) throw StateError('Chưa có vị trí hiện tại');

    ref.keepAlive();

    return ref.read(routingDataSourceProvider).route(
      fromLat: origin.lat,
      fromLng: origin.lng,
      toLat: dest.toLat,
      toLng: dest.toLng,
    );
  },
);