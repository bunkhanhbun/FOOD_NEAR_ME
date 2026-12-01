import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/utils/opening_hours_utils.dart';
import '../../domain/entities/restaurant.dart';

/// Đồng hồ thời gian thực: phát giá trị mới ĐÚNG vào đầu mỗi phút (hh:mm:00),
/// để quán chuyển Mở <-> Đóng đúng giờ mà không cần thao tác gì.
/// Widget nào hiển thị trạng thái mở/đóng chỉ cần `ref.watch(liveClockProvider)`.
final liveClockProvider = StreamProvider<DateTime>((ref) async* {
  while (true) {
    final now = DateTime.now();
    yield now;

    final nextMinute =
    DateTime(now.year, now.month, now.day, now.hour, now.minute + 1);
    var wait = nextMinute.difference(DateTime.now()) +
        const Duration(milliseconds: 300); // trễ nhẹ để chắc chắn đã sang phút mới
    if (wait.isNegative || wait.inMilliseconds < 500) {
      wait = const Duration(seconds: 1);
    }
    await Future<void>.delayed(wait);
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
