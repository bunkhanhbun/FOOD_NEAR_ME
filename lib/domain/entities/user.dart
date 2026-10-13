enum UserRole { user, admin }

class AppUser {
  final String id;
  final String displayName;
  final String email;
  final String? photoUrl;
  final UserRole role;
  final List<SavedAddress> savedAddresses;
  final List<String> favoriteRestaurantIds;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.displayName,
    required this.email,
    this.photoUrl,
    required this.role,
    required this.savedAddresses,
    required this.favoriteRestaurantIds,
    required this.createdAt,
  });

  bool get isAdmin => role == UserRole.admin;

  AppUser copyWith({
    String? displayName,
    String? photoUrl,
    UserRole? role,
    List<SavedAddress>? savedAddresses,
    List<String>? favoriteRestaurantIds,
  }) =>
      AppUser(
        id: id,
        displayName: displayName ?? this.displayName,
        email: email,
        photoUrl: photoUrl ?? this.photoUrl,
        role: role ?? this.role,
        savedAddresses: savedAddresses ?? this.savedAddresses,
        favoriteRestaurantIds:
        favoriteRestaurantIds ?? this.favoriteRestaurantIds,
        createdAt: createdAt,
      );
}

class SavedAddress {
  final String label;   // "Nhà riêng", "Công ty"
  final String address;
  final double lat;
  final double lng;

  const SavedAddress({
    required this.label,
    required this.address,
    required this.lat,
    required this.lng,
  });
}