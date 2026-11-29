import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/datasources/remote/firebase_datasource.dart';
import '../../data/datasources/remote/overpass_datasource.dart';
import '../../data/datasources/local/hive_local_datasource.dart';
import '../../data/repositories/user_repository_impl.dart';
import '../../data/repositories/restaurant_repository_impl.dart';
import '../../domain/entities/user.dart';
import '../../domain/repositories/user_repository.dart';
import '../../domain/repositories/restaurant_repository.dart';
import '../../data/datasources/remote/api_datasource.dart';

// ── Infrastructure Providers ───────────────────
final firebaseDataSourceProvider =
Provider((_) => FirebaseDataSource());

final overpassDataSourceProvider =
Provider((_) => OverpassDataSource());

final apiDataSourceProvider =
Provider((_) => ApiDataSource());

final localDataSourceProvider =
Provider((_) => HiveLocalDataSource());

final userRepositoryProvider = Provider<UserRepository>((ref) =>
    UserRepositoryImpl(
      firebase: ref.read(firebaseDataSourceProvider),
    ));

final restaurantRepositoryProvider =
Provider<RestaurantRepository>((ref) =>
    RestaurantRepositoryImpl(
      firebase: ref.read(firebaseDataSourceProvider),
      api: ref.read(apiDataSourceProvider),
      overpass: ref.read(overpassDataSourceProvider),
      local: ref.read(localDataSourceProvider),
    ));

// ── Auth State ─────────────────────────────────
final authStateProvider = StreamProvider<User?>(
        (_) => FirebaseAuth.instance.authStateChanges());

final currentFirebaseUserProvider = Provider<User?>(
        (ref) => ref.watch(authStateProvider).valueOrNull);

// ── Current App User ───────────────────────────
final currentUserProvider = StreamProvider<AppUser?>((ref) {
  final firebaseUser = ref.watch(currentFirebaseUserProvider);

  if (firebaseUser == null) return Stream.value(null);

  //  Trực tiếp watch Firestore theo UID thật
  return ref
      .read(firebaseDataSourceProvider)
      .watchCurrentUser(firebaseUser.uid);
});

// ── Auth Notifier ──────────────────────────────
class AuthNotifier extends StateNotifier<AsyncValue<void>> {
  final UserRepository _repo;

  AuthNotifier(this._repo) : super(const AsyncData(null));

  Future<void> signIn(String email, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
            () => _repo.signInWithEmail(email, password));
  }

  Future<void> signUp(
      String email, String password, String name) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
            () => _repo.signUpWithEmail(email, password, name));
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    state =
    await AsyncValue.guard(() => _repo.signOut());
  }

  String friendlyError(String error) {
    if (error.contains('user-not-found')) return 'Email không tồn tại';
    if (error.contains('wrong-password')) return 'Sai mật khẩu';
    if (error.contains('email-already')) return 'Email đã được đăng ký';
    if (error.contains('invalid-email')) return 'Email không hợp lệ';
    if (error.contains('network-request')) return 'Không có kết nối mạng';
    if (error.contains('too-many-requests')) return 'Thử lại sau vài phút';
    return 'Có lỗi xảy ra, thử lại nhé!';
  }
}

final authNotifierProvider =
StateNotifierProvider<AuthNotifier, AsyncValue<void>>(
        (ref) => AuthNotifier(ref.read(userRepositoryProvider)));