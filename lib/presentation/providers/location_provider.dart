import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../domain/entities/user.dart';

class LocationState {
  final double? lat;
  final double? lng;
  final String? address;
  final bool isLoading;
  final String? error;
  final LocationSource source;

  const LocationState({
    this.lat,
    this.lng,
    this.address,
    this.isLoading = false,
    this.error,
    this.source = LocationSource.gps,
  });

  bool get hasLocation => lat != null && lng != null;

  LocationState copyWith({
    double? lat,
    double? lng,
    String? address,
    bool? isLoading,
    String? error,
    LocationSource? source,
  }) =>
      LocationState(
        lat: lat ?? this.lat,
        lng: lng ?? this.lng,
        address: address ?? this.address,
        isLoading: isLoading ?? this.isLoading,
        error: error,
        source: source ?? this.source,
      );
}

enum LocationSource { gps, savedAddress }

class LocationNotifier extends StateNotifier<LocationState> {
  LocationNotifier() : super(const LocationState()) {
    getCurrentLocation();
  }

  Future<void> getCurrentLocation() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      // Kiểm tra permission
      LocationPermission permission =
      await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          state = state.copyWith(
            isLoading: false,
            error: 'Vui lòng cấp quyền vị trí',
          );
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        state = state.copyWith(
          isLoading: false,
          error: 'Vào Settings để cấp quyền vị trí',
        );
        return;
      }

      // Lấy vị trí
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );

      state = state.copyWith(
        lat: position.latitude,
        lng: position.longitude,
        isLoading: false,
        source: LocationSource.gps,
        address: 'Vị trí hiện tại',
      );
    } catch (e) {
      // Dùng vị trí mặc định (Hà Nội) nếu lỗi
      state = state.copyWith(
        lat: 21.0285,
        lng: 105.8542,
        isLoading: false,
        address: 'Hà Nội (mặc định)',
        error: 'Không thể lấy vị trí thật',
      );
    }
  }

  void setLocation(double lat, double lng, String address) {
    state = state.copyWith(
      lat: lat,
      lng: lng,
      address: address,
      source: LocationSource.savedAddress,
    );
  }

  void setSavedAddress(SavedAddress address) {
    setLocation(address.lat, address.lng, address.label);
  }
}

final locationProvider =
StateNotifierProvider<LocationNotifier, LocationState>(
        (_) => LocationNotifier());