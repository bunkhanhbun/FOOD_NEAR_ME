import 'package:hive_flutter/hive_flutter.dart';

class HiveLocalDataSource {
  static const _settingsBox    = 'settings_box';
  static const _searchBox      = 'search_history_box';
  static const _restaurantBox  = 'restaurant_cache_box';

  static Future<void> init() async {
    await Hive.initFlutter();
    await Future.wait([
      Hive.openBox(_settingsBox),
      Hive.openBox<String>(_searchBox),
      Hive.openBox<Map>(_restaurantBox),
    ]);
  }

  Box get _settings  => Hive.box(_settingsBox);
  Box<String> get _search => Hive.box<String>(_searchBox);
  Box<Map> get _cache => Hive.box<Map>(_restaurantBox);

  // ── Settings ───────────────────────────────────
  Future<void> setDarkMode(bool v) =>
      _settings.put('darkMode', v);
  bool getDarkMode() =>
      _settings.get('darkMode', defaultValue: false) as bool;

  // ── Search History ─────────────────────────────
  List<String> getSearchHistory() =>
      _search.values.toList().reversed.take(10).toList();

  Future<void> addSearchHistory(String query) async {
    if (query.isEmpty) return;
    // Xoá nếu đã có
    final existing = _search.values
        .toList()
        .indexWhere((v) => v == query);
    if (existing != -1) await _search.deleteAt(existing);
    await _search.add(query);
  }

  Future<void> clearSearchHistory() => _search.clear();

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