import '../../domain/entities/user.dart';
import 'package:flutter/foundation.dart';
class AppUserModel extends AppUser {
  const AppUserModel({
    required super.id,
    required super.displayName,
    required super.email,
    super.photoUrl,
    required super.role,
    required super.savedAddresses,
    required super.favoriteRestaurantIds,
    required super.createdAt,
  });

  factory AppUserModel.fromFirestore(
      Map<String, dynamic> map, String uid) {

    // ✅ Trim tất cả keys để loại bỏ space thừa
    final cleanMap = map.map(
          (key, value) => MapEntry(key.trim(), value),
    );

    debugPrint('🧹 Clean map keys: ${cleanMap.keys.toList()}');

    return AppUserModel(
      id: uid,
      displayName: cleanMap['displayName'] as String? ?? 'Người dùng',
      email: cleanMap['email'] as String? ?? '',
      photoUrl: cleanMap['photoUrl'] as String?,
      role: (cleanMap['role'] as String? ?? '').trim() == 'admin'
          ? UserRole.admin
          : UserRole.user,
      savedAddresses: (cleanMap['saved_addresses'] as List<dynamic>?)
          ?.where((a) => a is Map)
          .map((a) => SavedAddressModel.fromMap(
          Map<String, dynamic>.from(a as Map)))
          .toList() ??
          [],
      favoriteRestaurantIds:
      (cleanMap['favorite_restaurants'] as List?)
          ?.where((e) => e is String && e.isNotEmpty)
          .cast<String>()
          .toList() ??
          [],
      createdAt: DateTime.fromMillisecondsSinceEpoch(
          (cleanMap['createdAt'] as num?)?.toInt() ??
              DateTime.now().millisecondsSinceEpoch),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'displayName': displayName,
    'email': email,
    'photoUrl': photoUrl,
    'role': role.name,
    'saved_addresses': savedAddresses
        .map((a) => SavedAddressModel.fromEntity(a).toMap())
        .toList(),
    'favorite_restaurants': favoriteRestaurantIds,
    'createdAt': createdAt.millisecondsSinceEpoch,
  };

  factory AppUserModel.fromFirebaseUser(
      dynamic firebaseUser,
      ) =>
      AppUserModel(
        id: firebaseUser.uid as String,
        displayName: ((firebaseUser.displayName as String?)?.trim().isNotEmpty ?? false)
            ? (firebaseUser.displayName as String).trim()
            : ((firebaseUser.email as String?) ?? '').split('@').first,
        email: firebaseUser.email as String? ?? '',
        photoUrl: firebaseUser.photoURL as String?,
        role: UserRole.user,
        savedAddresses: [],
        favoriteRestaurantIds: [],
        createdAt: DateTime.now(),
      );
}

class SavedAddressModel extends SavedAddress {
  const SavedAddressModel({
    required super.label,
    required super.address,
    required super.lat,
    required super.lng,
  });

  factory SavedAddressModel.fromMap(Map<String, dynamic> map) =>
      SavedAddressModel(
        label: map['label'] as String? ?? '',
        address: map['address'] as String? ?? '',
        lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
        lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
      );

  factory SavedAddressModel.fromEntity(SavedAddress e) =>
      SavedAddressModel(
        label: e.label,
        address: e.address,
        lat: e.lat,
        lng: e.lng,
      );

  Map<String, dynamic> toMap() => {
    'label': label,
    'address': address,
    'lat': lat,
    'lng': lng,
  };
}