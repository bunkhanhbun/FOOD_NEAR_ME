import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/local/hive_local_datasource.dart';
import 'auth_provider.dart';

class SearchHistoryNotifier extends StateNotifier<List<String>> {
  final HiveLocalDataSource _local;
  final String _uid;

  SearchHistoryNotifier(HiveLocalDataSource local, String uid)
      : _local = local,
        _uid = uid,
        super(local.getSearchHistory(uid));

  Future<void> add(String query) async {
    await _local.addSearchHistory(_uid, query);
    state = _local.getSearchHistory(_uid);
  }

  Future<void> remove(String query) async {
    await _local.removeSearchHistory(_uid, query);
    state = _local.getSearchHistory(_uid);
  }

  Future<void> clear() async {
    await _local.clearSearchHistory(_uid);
    state = const [];
  }
}

// Theo dõi tài khoản đang đăng nhập: đổi tài khoản thì provider được tạo lại
// với danh sách của tài khoản mới.
final searchHistoryProvider =
StateNotifierProvider<SearchHistoryNotifier, List<String>>((ref) {
  final uid = ref.watch(currentFirebaseUserProvider)?.uid ?? 'guest';
  return SearchHistoryNotifier(ref.read(localDataSourceProvider), uid);
});