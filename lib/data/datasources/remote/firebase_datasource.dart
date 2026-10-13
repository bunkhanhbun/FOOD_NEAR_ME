import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../models/user_model.dart';
import '../../models/restaurant_model.dart';
import '../../../domain/entities/restaurant.dart';
import 'package:flutter/foundation.dart';

class FirebaseDataSource {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  FirebaseDataSource({
    FirebaseFirestore? db,
    FirebaseAuth? auth,
  })  : _db = db ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  // ── Shortcuts ──────────────────────────────────
  CollectionReference get _users =>
      _db.collection('users');
  CollectionReference get _restaurants =>
      _db.collection('restaurants');
  CollectionReference get _reviews =>
      _db.collection('reviews');
  String? get _uid => _auth.currentUser?.uid;

  // ── Auth ───────────────────────────────────────
  Stream<User?> get authStateChanges =>
      _auth.authStateChanges();

  Future<UserCredential> signInWithEmail(
      String email, String password) =>
      _auth.signInWithEmailAndPassword(
          email: email, password: password);

  Future<UserCredential> signUpWithEmail(
      String email, String password) =>
      _auth.createUserWithEmailAndPassword(
          email: email, password: password);

  Future<void> signOut() => _auth.signOut();

  // ── Users ──────────────────────────────────────
  Future<void> createUser(AppUserModel user) =>
      _users.doc(user.id).set(user.toFirestore());

  Stream<AppUserModel?> watchCurrentUser(String uid) {
    debugPrint('🔍 Watching user uid: $uid');
    return _users.doc(uid).snapshots().map((d) {
      debugPrint('📄 Document exists: ${d.exists}');
      if (!d.exists) return null;
      final data = d.data() as Map<String, dynamic>;
      debugPrint('📄 Raw data: $data');
      final user = AppUserModel.fromFirestore(data, d.id);
      debugPrint('✅ Parsed role: ${user.role}');
      return user;
    });
  }

  Future<AppUserModel?> getUserById(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists) return null;
    return AppUserModel.fromFirestore(
        doc.data() as Map<String, dynamic>, doc.id);
  }

  Future<void> updateUser(Map<String, dynamic> data) async {
    if (_uid == null) return;
    await _users.doc(_uid).set(data, SetOptions(merge: true));
  }

  Future<void> toggleFavoriteRestaurant(
      String restaurantId, bool add) async {
    if (_uid == null) return;
    await _users.doc(_uid).update({
      'favorite_restaurants': add
          ? FieldValue.arrayUnion([restaurantId])
          : FieldValue.arrayRemove([restaurantId]),
    });
  }

  // ── Reviews ─────────────────────────────────────
  Future<void> addReview(
      String restaurantId,
      Map<String, dynamic> review,
      ) async {
    await _reviews.add({
      ...review,
      'restaurantId': restaurantId,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      'userId': _uid ?? 'anonymous',
    });
  }
  Stream<List<Map<String, dynamic>>> watchReviews(
      String restaurantId,
      ) {
    return _reviews
        .where('restaurantId', isEqualTo: restaurantId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (s) => s.docs
          .map(
            (d) => {
          ...d.data() as Map<String, dynamic>,
          'id': d.id,
        },
      )
          .toList(),
    );
  }

  Future<void> updateReview(
      String reviewId,
      Map<String, dynamic> data,
      ) async {
    await _reviews.doc(reviewId).update({
      ...data,
      'updatedAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> deleteReview(String reviewId) async {
    await _reviews.doc(reviewId).delete();
  }

  // ── Restaurants READ ───────────────────────────
  Stream<List<RestaurantModel>> watchRestaurants() =>
      _restaurants
          .orderBy('view_count', descending: true)
          .snapshots()
          .map((s) => s.docs
          .map((d) => RestaurantModel.fromFirestore(
          d.data() as Map<String, dynamic>, d.id))
          .toList());
  // Lấy quán gần vị trí, có filter category nếu cần
  Future<List<RestaurantModel>> getNearbyRestaurants({
    required double lat,
    required double lng,
    double radiusKm = 5.0,
    String? category,
  }) async {
    Query query = _restaurants;
    if (category != null && category != 'all') {
      query = query.where('category', isEqualTo: category);
    }
    final snap = await query.get();
    return snap.docs
        .map((d) => RestaurantModel.fromFirestore(
        d.data() as Map<String, dynamic>, d.id))
        .toList();
  }
  // Lấy top 10 quán trending trong bán kính 5km
  Future<List<RestaurantModel>> getTrendingRestaurants() async {
    final snap = await _restaurants
        .orderBy('view_count', descending: true)
        .limit(10)
        .get();
    return snap.docs
        .map((d) => RestaurantModel.fromFirestore(
        d.data() as Map<String, dynamic>, d.id))
        .toList();
  }
  // Lấy tất cả món flash sale trong bán kính 5km
  Future<RestaurantModel?> getRestaurantById(String id) async {
    final doc = await _restaurants.doc(id).get();
    if (!doc.exists) return null;
    return RestaurantModel.fromFirestore(
        doc.data() as Map<String, dynamic>, doc.id);
  }
  //tim kiem theo ten, dia chi, category, hashtag, mon an noi bat
  Future<List<RestaurantModel>> searchRestaurants(String query) async {
    final q = query.toLowerCase().trim();
    if (q.isEmpty) return [];

    final snap = await _restaurants.get();

    final restaurants = snap.docs
        .map((d) => RestaurantModel.fromFirestore(
      d.data() as Map<String, dynamic>,
      d.id,
    ))
        .toList();

    return restaurants.where((r) {
      final name = r.name.toLowerCase();
      final address = r.address.toLowerCase();
      final category = r.category.toLowerCase();
      final hashtags = r.hashtags.join(' ').toLowerCase();
      final dishes = r.featuredDishes
          .map((d) => '${d.name} ${d.description ?? ''}')
          .join(' ')
          .toLowerCase();

      return name.contains(q) ||
          address.contains(q) ||
          category.contains(q) ||
          hashtags.contains(q) ||
          dishes.contains(q);
    }).toList();
  }

  // ── Restaurants WRITE ──────────────────────────
  Future<String> addRestaurant(
      RestaurantModel restaurant) async {
    final ref =
    await _restaurants.add(restaurant.toFirestore());
    return ref.id;
  }

  Future<void> updateRestaurant(
      RestaurantModel restaurant) async {
    await _restaurants
        .doc(restaurant.id)
        .update(restaurant.toFirestore());
  }
  // Xóa quán và tất cả reviews liên quan
  Future<void> deleteRestaurant(String id) async {
    await _restaurants.doc(id).delete();
  }
  // Tăng view count khi người dùng xem chi tiết quán
  Future<void> incrementViewCount(String id) async {
    await _restaurants.doc(id).update({
      'view_count': FieldValue.increment(1),
    });
  }

  // ── Dishes ─────────────────────────────────────
  Future<void> addDish(
      String restaurantId, Map<String, dynamic> dish) async {
    await _restaurants.doc(restaurantId).update({
      'featured_dishes': FieldValue.arrayUnion([dish]),
    });
  }

  Future<void> toggleFlashSale(String restaurantId,
      String dishId, bool isFlashSale) async {
    final doc = await _restaurants.doc(restaurantId).get();
    final data = doc.data() as Map<String, dynamic>;

    final dishes = List<Map<String, dynamic>>.from(
      data['featured_dishes'] as List? ?? [],
    );

    final index = dishes.indexWhere((d) => d['id'] == dishId);

    if (index != -1) {
      dishes[index]['is_flash_sale'] = isFlashSale;

      // Khi bật lại Flash Sale, phải tạo hạn mới 24 giờ.
      // Nếu giữ flash_sale_end cũ thì sale đã hết hạn sẽ không hiện lại.
      dishes[index]['flash_sale_end'] = isFlashSale
          ? DateTime.now()
          .add(const Duration(hours: 24))
          .millisecondsSinceEpoch
          : null;

      await _restaurants.doc(restaurantId).update({
        'featured_dishes': dishes,
      });
    }
  }
  Future<void> updateDish(
      String restaurantId,
      Map<String, dynamic> updatedDish,
      ) async {
    final doc = await _restaurants.doc(restaurantId).get();
    final data = doc.data() as Map<String, dynamic>;

    final dishes = List<Map<String, dynamic>>.from(
      data['featured_dishes'] as List? ?? [],
    );

    final index = dishes.indexWhere(
          (d) => d['id'] == updatedDish['id'],
    );

    if (index != -1) {
      dishes[index] = updatedDish;

      await _restaurants.doc(restaurantId).update({
        'featured_dishes': dishes,
      });
    }
  }

  Future<void> deleteDish(
      String restaurantId,
      String dishId,
      ) async {
    final doc = await _restaurants.doc(restaurantId).get();
    final data = doc.data() as Map<String, dynamic>;

    final dishes = List<Map<String, dynamic>>.from(
      data['featured_dishes'] as List? ?? [],
    );

    dishes.removeWhere((d) => d['id'] == dishId);

    await _restaurants.doc(restaurantId).update({
      'featured_dishes': dishes,
    });
  }

  // ── Admin Stats ────────────────────────────────
  Future<int> getTotalUsers() async {
    final snap = await _users.count().get();
    return snap.count ?? 0;
  }

  Future<int> getTotalRestaurants() async {
    final snap = await _restaurants.count().get();
    return snap.count ?? 0;
  }

  Future<List<RestaurantModel>> getTop5Restaurants() async {
    final snap = await _restaurants
        .orderBy('view_count', descending: true)
        .limit(5)
        .get();
    return snap.docs
        .map((d) => RestaurantModel.fromFirestore(
        d.data() as Map<String, dynamic>, d.id))
        .toList();
  }
}