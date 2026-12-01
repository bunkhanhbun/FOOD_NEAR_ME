import 'package:cloud_firestore/cloud_firestore.dart';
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
import 'package:google_sign_in/google_sign_in.dart';
// ── Infrastructure Providers ───────────────────
final firebaseDataSourceProvider = Provider((_) => FirebaseDataSource());

final overpassDataSourceProvider = Provider((_) => OverpassDataSource());

final apiDataSourceProvider = Provider((_) => ApiDataSource());

final localDataSourceProvider = Provider((_) => HiveLocalDataSource());

final userRepositoryProvider = Provider<UserRepository>((ref) =>
    UserRepositoryImpl(
      firebase: ref.read(firebaseDataSourceProvider),
    ));

final restaurantRepositoryProvider =
Provider<RestaurantRepository>((ref) => RestaurantRepositoryImpl(
  firebase: ref.read(firebaseDataSourceProvider),
  api: ref.read(apiDataSourceProvider),
  overpass: ref.read(overpassDataSourceProvider),
  local: ref.read(localDataSourceProvider),
));

// ── Auth State ─────────────────────────────────
final authStateProvider =
StreamProvider<User?>((_) => FirebaseAuth.instance.authStateChanges());

final currentFirebaseUserProvider =
Provider<User?>((ref) => ref.watch(authStateProvider).valueOrNull);

// ── Current App User ───────────────────────────
final currentUserProvider = StreamProvider<AppUser?>((ref) {
  final firebaseUser = ref.watch(currentFirebaseUserProvider);

  if (firebaseUser == null) return Stream.value(null);

  return ref
      .read(firebaseDataSourceProvider)
      .watchCurrentUser(firebaseUser.uid);
});

// ── Auth Notifier ──────────────────────────────
class AuthNotifier extends StateNotifier<AsyncValue<void>> {
  final UserRepository _repo;

  AuthNotifier(this._repo) : super(const AsyncData(null));

  void clearError() {
    if (state.hasError) {
      state = const AsyncData(null);
    }
  }

  Future<void> _ensureSocialUserDoc(User? user) async {
    if (user == null) return;
    final ref = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'id': user.uid,
        'email': user.email ?? '',
        'name': (user.displayName != null && user.displayName!.trim().isNotEmpty)
            ? user.displayName!.trim()
            : (user.email?.split('@').first ?? 'Người dùng'),
        'avatarUrl': user.photoURL,
        'role': 'user',
        'favorite_restaurants': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<bool> signIn(String email, String password) async {
    state = const AsyncLoading();
    final next =
    await AsyncValue.guard(() => _repo.signInWithEmail(email, password));
    state = next;
    return !next.hasError;
  }

  Future<bool> signUp(String email, String password, String name) async {
    state = const AsyncLoading();
    final next = await AsyncValue.guard(
            () => _repo.signUpWithEmail(email, password, name));
    state = next;
    return !next.hasError;
  }

  Future<bool> signInWithGoogle() async {
    state = const AsyncLoading();
    final next = await AsyncValue.guard(() async {
      final signIn = GoogleSignIn.instance;
      await signIn.initialize();
      await signIn.signOut(); // Đảm bảo luôn hiện bảng chọn tài khoản
      final googleUser = await signIn.authenticate();
      final idToken = googleUser.authentication.idToken;
      if (idToken == null) {
        throw FirebaseAuthException(code: 'invalid-credential');
      }
      final credential = GoogleAuthProvider.credential(
        idToken: idToken,
      );
      final cred =
      await FirebaseAuth.instance.signInWithCredential(credential);
      await _ensureSocialUserDoc(cred.user);
    });
    state = next;
    return !next.hasError;
  }

  Future<bool> signInWithFacebook() async {
    state = const AsyncLoading();
    final next = await AsyncValue.guard(() async {
      final provider = FacebookAuthProvider()
        ..addScope('email')
        ..addScope('public_profile');
      final cred = await FirebaseAuth.instance.signInWithProvider(provider);
      await _ensureSocialUserDoc(cred.user);
    });
    state = next;
    return !next.hasError;
  }

  Future<void> sendPasswordReset(String email) async {
    await FirebaseAuth.instance.sendPasswordResetEmail(email: email.trim());
  }

  Future<void> signOut() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _repo.signOut());
  }

  String friendlyError(Object error) {
    final code = error is FirebaseAuthException
        ? error.code.toLowerCase()
        : error.toString().toLowerCase();

    if (code.contains('canceled') ||
        code.contains('cancelled') ||
        code.contains('popup-closed-by-user') ||
        code.contains('web-context-canceled')) {
      return 'Bạn đã hủy quá trình đăng nhập.';
    }
    if (code.contains('account-exists-with-different-credential')) {
      return 'Email này đã liên kết với phương thức đăng nhập khác (Email hoặc Google/Facebook).';
    }
    if (code.contains('invalid-credential') ||
        code.contains('invalid_login_credentials')) {
      return 'Email hoặc mật khẩu chưa chính xác. Vui lòng kiểm tra lại!';
    }
    if (code.contains('wrong-password')) {
      return 'Sai mật khẩu! Bạn có thể bấm "Quên mật khẩu?" để đặt lại.';
    }
    if (code.contains('user-not-found')) {
      return 'Email này chưa được đăng ký tài khoản.';
    }
    if (code.contains('email-already-in-use') ||
        code.contains('email-already')) {
      return 'Email này đã được sử dụng. Hãy đăng nhập hoặc dùng email khác.';
    }
    if (code.contains('invalid-email')) {
      return 'Định dạng email không hợp lệ (vd: ten@gmail.com).';
    }
    if (code.contains('weak-password')) {
      return 'Mật khẩu quá yếu, vui lòng nhập tối thiểu 6 ký tự.';
    }
    if (code.contains('operation-not-allowed')) {
      return 'Phương thức đăng nhập này chưa được bật trên Firebase Console.';
    }
    if (code.contains('too-many-requests')) {
      return 'Bạn đã thử quá nhiều lần. Vui lòng đợi ít phút rồi thử lại.';
    }
    if (code.contains('network-request')) {
      return 'Không có kết nối mạng. Vui lòng kiểm tra Wi-Fi hoặc 4G/5G.';
    }
    return 'Không thể xác thực lúc này. Vui lòng thử lại!';
  }
}

final authNotifierProvider =
StateNotifierProvider<AuthNotifier, AsyncValue<void>>(
        (ref) => AuthNotifier(ref.read(userRepositoryProvider)));