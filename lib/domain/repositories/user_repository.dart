import '../entities/user.dart';

abstract class UserRepository {
  Stream<AppUser?> watchCurrentUser();
  Future<AppUser?> getUserById(String id);
  Future<void> createUser(AppUser user);
  Future<void> updateUser(AppUser user);
  Future<void> toggleFavoriteRestaurant(String restaurantId, bool add);
  Future<void> addSavedAddress(SavedAddress address);
  Future<void> removeSavedAddress(String label);
  Future<void> signInWithEmail(String email, String password);
  Future<void> signUpWithEmail(String email, String password, String name);
  Future<void> signOut();
}