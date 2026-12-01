import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/opening_hours_utils.dart';
import '../../domain/entities/restaurant.dart';

/// Cập nhật thời gian thực mỗi 15 giây để tự động đổi trạng thái mở/đóng cửa.
final liveClockProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  await for (final _ in Stream<void>.periodic(const Duration(seconds: 15))) {
    yield DateTime.now();
  }
});

/// Trả về trạng thái mở/đóng cửa theo thời gian thực của một quán.
final restaurantLiveOpenProvider =
Provider.family<bool, Restaurant>((ref, restaurant) {
  final now = ref.watch(liveClockProvider).valueOrNull ?? DateTime.now();
  return OpeningHoursUtils.isOpenNow(
    openingHours: restaurant.openingHours,
    fallbackIsOpen: restaurant.isOpen,
    now: now,
  );
});