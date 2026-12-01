import 'package:flutter/material.dart';

class OpeningHoursRange {
  final int startMinutes; // 0..1439
  final int endMinutes;   // 0..1440 (1440 = 24:00)

  const OpeningHoursRange({
    required this.startMinutes,
    required this.endMinutes,
  });

  String get formatted =>
      '${OpeningHoursUtils.formatMinutes(startMinutes)} - ${OpeningHoursUtils.formatMinutes(endMinutes)}';

  bool isOpenAt(DateTime now) {
    final current = now.hour * 60 + now.minute;
    if (startMinutes == endMinutes) {
      // Mở 24/24
      return true;
    }
    if (startMinutes < endMinutes) {
      // Trong cùng ngày, ví dụ 08:00 (480) - 22:00 (1320)
      return current >= startMinutes && current < endMinutes;
    } else {
      // Mở qua đêm, ví dụ 18:00 (1080) - 02:00 (120)
      return current >= startMinutes || current < endMinutes;
    }
  }
}

class OpeningHoursUtils {
  OpeningHoursUtils._();

  static String formatMinutes(int totalMinutes) {
    final clamped = totalMinutes.clamp(0, 1440);
    if (clamped == 1440) return '24:00';
    final h = clamped ~/ 60;
    final m = clamped % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  /// Phân tích chuỗi giờ mở cửa từ Firestore, ví dụ:
  /// - "08:00 - 22:00"
  /// - "07:30 – 21:30"
  /// - "20:00" (dữ liệu cũ chỉ có giờ đóng -> mặc định mở từ 07:00)
  static OpeningHoursRange? parse(String? raw) {
    if (raw == null) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;

    final matches = RegExp(r'(\d{1,2})\s*[:hH]\s*(\d{0,2})').allMatches(text).toList();
    if (matches.isEmpty) return null;

    int toMinutes(RegExpMatch m) {
      final h = int.tryParse(m.group(1) ?? '') ?? 0;
      final minStr = m.group(2) ?? '';
      final min = minStr.isEmpty ? 0 : (int.tryParse(minStr) ?? 0);
      if (h == 24 && min == 0) return 1440;
      return (h.clamp(0, 23)) * 60 + (min.clamp(0, 59));
    }

    if (matches.length >= 2) {
      return OpeningHoursRange(
        startMinutes: toMinutes(matches[0]),
        endMinutes: toMinutes(matches[1]),
      );
    }

    // Nếu admin cũ chỉ nhập 1 mốc giờ (ví dụ "20:00"), hiểu là đóng cửa lúc 20:00, mở từ 07:00
    final single = toMinutes(matches[0]);
    return OpeningHoursRange(
      startMinutes: 7 * 60,
      endMinutes: single,
    );
  }

  /// Tính trạng thái mở/đóng theo thời gian thực.
  /// Nếu quán chưa cấu hình khung giờ hợp lệ thì fallback về cờ [fallbackIsOpen].
  static bool isOpenNow({
    required String? openingHours,
    required bool fallbackIsOpen,
    DateTime? now,
  }) {
    final range = parse(openingHours);
    if (range == null) return fallbackIsOpen;
    return range.isOpenAt(now ?? DateTime.now());
  }

  static TimeOfDay minutesToTimeOfDay(int totalMinutes) {
    final clamped = totalMinutes.clamp(0, 1439);
    return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
  }

  static int timeOfDayToMinutes(TimeOfDay t) => t.hour * 60 + t.minute;
}