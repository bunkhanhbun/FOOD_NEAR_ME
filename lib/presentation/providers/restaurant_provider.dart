import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/restaurant.dart';
import 'auth_provider.dart';
import 'location_provider.dart';

// ── Filter State ───────────────────────────────
class RestaurantFilter {
  static const Object _unset = Object();

  final String? category;
  final double radiusKm;
  final String? searchQuery;

  const RestaurantFilter({
    this.category,
    // Dùng chế độ lấy tất cả Firestore để mục "Tất cả" ở trang chủ hiển thị đủ quán.
    this.radiusKm = 9999.0,
    this.searchQuery,
  });

  RestaurantFilter copyWith({
    Object? category = _unset,
    double? radiusKm,
    String? searchQuery,
  }) =>
      RestaurantFilter(
        // Cho phép truyền category: null để quay lại mục "Tất cả".
        category: identical(category, _unset) ? this.category : category as String?,
        radiusKm: radiusKm ?? this.radiusKm,
        searchQuery: searchQuery ?? this.searchQuery,
      );
}

final restaurantFilterProvider =
StateProvider<RestaurantFilter>(
        (_) => const RestaurantFilter());

// ── Nearby Restaurants ─────────────────────────
final nearbyRestaurantsProvider =
FutureProvider<List<Restaurant>>((ref) async {
  final location = ref.watch(locationProvider);
  final filter = ref.watch(restaurantFilterProvider);

  if (!location.hasLocation) return [];

  return ref.read(restaurantRepositoryProvider).getNearbyRestaurants(
    lat: location.lat!,
    lng: location.lng!,
    radiusKm: filter.radiusKm,
    category: filter.category,
  );
});

// ── Trending ───────────────────────────────────
final trendingRestaurantsProvider =
FutureProvider<List<Restaurant>>((ref) async {
  final location = ref.watch(locationProvider);
  if (!location.hasLocation) return [];

  return ref
      .read(restaurantRepositoryProvider)
      .getTrendingRestaurants(
    lat: location.lat!,
    lng: location.lng!,
  );
});

// ── Flash Sale ─────────────────────────────────
final flashSaleDishesProvider =
FutureProvider<List<FeaturedDish>>((ref) async {
  final location = ref.watch(locationProvider);
  if (!location.hasLocation) return [];

  return ref
      .read(restaurantRepositoryProvider)
      .getFlashSaleDishes(
    lat: location.lat!,
    lng: location.lng!,
  );
});
// Flash sale với thông tin quán
// Lấy TẤT CẢ món đang Flash Sale từ Firestore, không giới hạn bán kính 5km.
// Trước đây dùng getNearbyRestaurants(radiusKm: 5.0) nên chỉ hiện các món thuộc
// những quán gần user; vì vậy bật nhiều món nhưng chỉ thấy khoảng 4 món.
final flashSaleWithRestaurantProvider =
StreamProvider<List<({FeaturedDish dish, String restaurantId, String restaurantName})>>(
      (ref) {
    return ref
        .read(restaurantRepositoryProvider)
        .watchRestaurants()
        .map((restaurants) {
      final result =
      <({FeaturedDish dish, String restaurantId, String restaurantName})>[];
      for (final r in restaurants) {
        for (final dish in r.featuredDishes) {
          if (dish.isFlashSaleActive) {
            result.add((
            dish: dish,
            restaurantId: r.id,
            restaurantName: r.name,
            ));
          }
        }
      }

      result.sort((a, b) {
        final aEnd =
            a.dish.flashSaleEnd ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bEnd =
            b.dish.flashSaleEnd ?? DateTime.fromMillisecondsSinceEpoch(0);
        return aEnd.compareTo(bEnd);
      });

      return result;
    });
  },
);

// ── Search ─────────────────────────────────────
final searchQueryProvider = StateProvider<String>((_) => '');

final searchResultsProvider =
FutureProvider<List<Restaurant>>((ref) async {
  final query = ref.watch(searchQueryProvider);
  if (query.isEmpty) return [];
  return ref
      .read(restaurantRepositoryProvider)
      .searchRestaurants(query);
});

final searchDishResultsProvider =
StreamProvider<List<({FeaturedDish dish, String restaurantId, String restaurantName})>>(
      (ref) {
    final query = ref.watch(searchQueryProvider).toLowerCase().trim();

    return ref
        .read(restaurantRepositoryProvider)
        .watchRestaurants()
        .map((restaurants) {
      if (query.isEmpty) return [];

      final result =
      <({FeaturedDish dish, String restaurantId, String restaurantName})>[];

      for (final r in restaurants) {
        for (final dish in r.featuredDishes) {
          final text =
          '${dish.name} ${dish.description ?? ''} ${r.name}'.toLowerCase();

          if (text.contains(query)) {
            result.add((
            dish: dish,
            restaurantId: r.id,
            restaurantName: r.name,
            ));
          }
        }
      }

      // Hiển thị TẤT CẢ món liên quan, nhưng món đang Flash Sale được đưa lên đầu.
      result.sort((a, b) {
        final aFlash = a.dish.isFlashSaleActive ? 1 : 0;
        final bFlash = b.dish.isFlashSaleActive ? 1 : 0;
        if (aFlash != bFlash) return bFlash.compareTo(aFlash);
        return a.dish.name.toLowerCase().compareTo(b.dish.name.toLowerCase());
      });

      return result;
    });
  },
);
// ── Restaurant Detail ──────────────────────────
final restaurantDetailProvider =
StreamProvider.family<Restaurant?, String>((ref, id) async* {
  final repo = ref.read(restaurantRepositoryProvider);
  await for (final restaurants in repo.watchRestaurants()) {
    final index = restaurants.indexWhere((r) => r.id == id);
    if (index != -1) {
      yield restaurants[index];
    } else {
      yield await repo.getRestaurantById(id);
    }
  }
});

// ── Favorites ──────────────────────────────────
final favoriteRestaurantIdsProvider = Provider<List<String>>((ref) {
  final user = ref.watch(currentUserProvider).valueOrNull;
  return user?.favoriteRestaurantIds ?? [];
});
// ── Hôm nay ăn gì ─────────────────────────────
// Lấy tất cả món ăn từ tất cả quán. Món đang Flash Sale được đưa lên đầu để ưu tiên random.
final todayDishSuggestionsProvider =
FutureProvider<List<({FeaturedDish dish, String restaurantId, String restaurantName})>>(
        (ref) async {
      final restaurants = await ref
          .read(restaurantRepositoryProvider)
          .watchRestaurants()
          .first;

      final flashSaleItems = <({FeaturedDish dish, String restaurantId, String restaurantName})>[];
      final normalItems = <({FeaturedDish dish, String restaurantId, String restaurantName})>[];

      for (final r in restaurants) {
        for (final dish in r.featuredDishes) {
          final item = (dish: dish, restaurantId: r.id, restaurantName: r.name);
          if (dish.isFlashSaleActive) {
            flashSaleItems.add(item);
          } else {
            normalItems.add(item);
          }
        }
      }

      return [...flashSaleItems, ...normalItems];
    });

// ── Ghi nhận lượt xem (chạy 1 lần cho mỗi quán) ──
final restaurantViewTrackerProvider =
FutureProvider.family<void, String>((ref, id) async {
  final repo = ref.read(restaurantRepositoryProvider);
  await repo.incrementViewCount(id);
  await repo.trackEvent(id, 'view');
  ref.invalidate(recommendationsProvider);
});

// ── Gợi ý cá nhân hóa ──────────────────────────
final recommendationsProvider = FutureProvider<List<Restaurant>>((ref) async {
  final location = ref.watch(locationProvider);
  if (!location.hasLocation) return [];
  return ref.read(restaurantRepositoryProvider).getRecommendations(
    lat: location.lat!,
    lng: location.lng!,
  );
});