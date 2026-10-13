import '../../domain/entities/user.dart';
import '../../domain/repositories/user_repository.dart';
import '../datasources/remote/firebase_datasource.dart';
import '../models/user_model.dart';
import 'package:flutter/foundation.dart';

class UserRepositoryImpl implements UserRepository {
  final FirebaseDataSource _firebase;

  UserRepositoryImpl({required FirebaseDataSource firebase})
      : _firebase = firebase;

  @override
  Stream<AppUser?> watchCurrentUser() async* {
    await for (final firebaseUser in _firebase.authStateChanges) {
      if (firebaseUser == null) {
        yield null;
      } else {
        yield* _firebase.watchCurrentUser(firebaseUser.uid);
      }
    }
  }

  @override
  Future<AppUser?> getUserById(String id) =>
      _firebase.getUserById(id);

  @override
  Future<void> createUser(AppUser user) =>
      _firebase.createUser(user as AppUserModel);

  @override
  Future<void> updateUser(AppUser user) =>
      _firebase.updateUser((user as AppUserModel).toFirestore());

  @override
  Future<void> toggleFavoriteRestaurant(
      String restaurantId, bool add) =>
      _firebase.toggleFavoriteRestaurant(restaurantId, add);

  @override
  Future<void> addSavedAddress(SavedAddress address) =>
      _firebase.updateUser({
        'saved_addresses': {
          'label': address.label,
          'address': address.address,
          'lat': address.lat,
          'lng': address.lng,
        }
      });

  @override
  Future<void> removeSavedAddress(String label) async {}

  @override
  Future<void> signInWithEmail(
      String email, String password) async {
    await _firebase.signInWithEmail(email, password);
  }

  @override
  Future<void> signUpWithEmail(
      String email, String password, String name) async {
    try {
      final cleanName = name.trim().isNotEmpty
          ? name.trim()
          : email.trim().split('@').first;

      final credential =
      await _firebase.signUpWithEmail(email.trim(), password);

      final firebaseUser = credential.user!;
      final uid = firebaseUser.uid;

      // ✅ Cập nhật tên vào Firebase Auth ngay sau khi tạo tài khoản.
      // Nếu màn hình Profile tự load trước Firestore, nó vẫn lấy đúng tên này.
      await firebaseUser.updateDisplayName(cleanName);
      await firebaseUser.reload();

      final newUser = AppUserModel(
        id: uid,
        displayName: cleanName,
        email: email.trim(),
        photoUrl: null,
        role: UserRole.user,
        savedAddresses: [],
        favoriteRestaurantIds: [],
        createdAt: DateTime.now(),
      );

      await _firebase.createUser(newUser);
      debugPrint('✅ Tạo user Firestore thành công: $uid - $cleanName');
    } catch (e) {
      debugPrint('❌ Lỗi signUp: $e');
      rethrow;
    }
  }

  @override
  Future<void> signOut() => _firebase.signOut();
}