import 'dart:math';

class LocationUtils {
  LocationUtils._();

  /// Tính khoảng cách giữa 2 điểm (km) - Haversine formula
  static double calculateDistance(
      double lat1, double lng1,
      double lat2, double lng2,
      ) {
    const r = 6371.0; // Bán kính Trái Đất (km)
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(lat1)) *
            cos(_toRad(lat2)) *
            sin(dLng / 2) *
            sin(dLng / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  static double _toRad(double deg) => deg * pi / 180;

  /// Format khoảng cách hiển thị
  static String formatDistance(double km) {
    if (km < 1) return '${(km * 1000).toInt()}m';
    return '${km.toStringAsFixed(1)}km';
  }

  /// Ước tính thời gian đi bộ (phút) - tốc độ 5km/h
  static int estimateWalkingMinutes(double km) {
    return (km / 5 * 60).ceil();
  }

  /// Ước tính thời gian đi xe (phút) - tốc độ 30km/h
  static int estimateDrivingMinutes(double km) {
    return (km / 30 * 60).ceil();
  }
}