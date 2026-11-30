import 'package:hive_flutter/hive_flutter.dart';

class HiveLocalDataSource {
  static const _settingsBox    = 'settings_box';
  static const _historyBox     = 'search_history_by_user';
  static const _restaurantBox  = 'restaurant_cache_box';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox(_settingsBox),
      Hive.openBox(_historyBox),
      Hive.openBox(_restaurantBox),
    ]);
  }

  Box get _settings => Hive.box(_settingsBox);
  Box get _history  => Hive.box(_historyBox);
  Box get _cache => Hive.box(_restaurantBox);

  // ── Settings ───────────────────────────────────
  Future<void> setDarkMode(bool v) =>
      _settings.put('darkMode', v);
  bool getDarkMode() =>
      _settings.get('darkMode', defaultValue: false) as bool;

  // ── Search History (theo từng tài khoản) ───────
  static const _maxHistory = 20;

  List<String> _readHistory(String uid) =>
      List<String>.from(_history.get(uid, defaultValue: <String>[]) as List);

  /// Mới nhất trước
  List<String> getSearchHistory(String uid) =>
      _readHistory(uid).reversed.take(_maxHistory).toList();

  Future<void> addSearchHistory(String uid, String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    final key = q.toLowerCase();

    // 1. Bỏ bản trùng (không phân biệt hoa thường)
    final list = _readHistory(uid)
      ..removeWhere((v) => v.toLowerCase() == key);

    // 2. Mục mới nhất chỉ là phần đầu của từ khóa này ("bun" -> "bun cha")
    //    thì thay thế nó thay vì thêm mục mới
    if (list.isNotEmpty && key.startsWith(list.last.toLowerCase())) {
      list.removeLast();
    }

    list.add(q);

    // 3. Giữ tối đa _maxHistory mục
    while (list.length > _maxHistory) {
      list.removeAt(0);
    }
    await _history.put(uid, list);
  }

  Future<void> removeSearchHistory(String uid, String query) async {
    final key = query.trim().toLowerCase();
    final list = _readHistory(uid)
      ..removeWhere((v) => v.toLowerCase() == key);
    await _history.put(uid, list);
  }

  Future<void> clearSearchHistory(String uid) => _history.delete(uid);

  // ── Restaurant Cache ───────────────────────────
  Future<void> cacheRestaurant(
      String id, Map<String, dynamic> data) =>
      _cache.put(id, data);

  Map<String, dynamic>? getCachedRestaurant(String id) {
    final v = _cache.get(id);
    return v != null ? Map<String, dynamic>.from(v) : null;
  }

  Future<void> clearCache() => _cache.clear();
}