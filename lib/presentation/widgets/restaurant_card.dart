import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/location_utils.dart';
import '../../../domain/entities/restaurant.dart';
import 'package:food_near_me/presentation/providers/auth_provider.dart';
import 'package:food_near_me/presentation/providers/clock_provider.dart';
import 'package:food_near_me/presentation/providers/location_provider.dart';
import 'package:food_near_me/presentation/providers/map_provider.dart';
import 'package:food_near_me/presentation/providers/restaurant_provider.dart';

/// Gốc tọa độ dùng chung cho các thẻ: làm tròn 4 chữ số (~11m) để GPS nhích nhẹ
/// không làm tính lại hàng loạt, và cùng khóa cache với đường đi trên bản đồ.
final _cardOriginProvider = Provider<({double lat, double lng})?>((ref) {
  return ref.watch(locationProvider.select((l) => l.hasLocation
      ? (
  lat: double.parse(l.lat!.toStringAsFixed(4)),
  lng: double.parse(l.lng!.toStringAsFixed(4)),
  )
      : null));
});

/// Khoảng cách ĐƯỜNG ĐI THẬT (OSRM) từ vị trí hiện tại tới quán.
/// - Có vị trí là tự tính ngay khi vào app, không cần bấm nút "vị trí của tôi".
/// - Chỉ nhận kết quả thật; nếu OSRM lỗi thì trả null và tự thử lại sau 10 giây
///   (trước đây kết quả chim bay bị coi là "đường thật" rồi bị lưu luôn).
final cardRoadDistanceProvider =
FutureProvider.family<double?, ({String id, double toLat, double toLng})>(
      (ref, target) async {
    final origin = ref.watch(_cardOriginProvider);
    if (origin == null) return null;

    final loc = ref.read(locationProvider);
    final km = await ref.read(routingDataSourceProvider).roadDistanceKm(
      fromLat: loc.lat ?? origin.lat,
      fromLng: loc.lng ?? origin.lng,
      toLat: target.toLat,
      toLng: target.toLng,
    );

    if (km == null) {
      final timer = Timer(const Duration(seconds: 10), ref.invalidateSelf);
      ref.onDispose(timer.cancel);
    }
    return km;
  },
);

String _resolveRestaurantDistance(WidgetRef ref, Restaurant restaurant) {
  // Quán đang được chọn trên bản đồ: dùng đúng số của tuyến đang vẽ
  final selectedRouteKm = ref.watch(mapProvider.select((s) =>
  s.selectedRestaurant?.id == restaurant.id ? s.routeDistanceKm : null));
  if (selectedRouteKm != null) {
    return LocationUtils.formatDistance(selectedRouteKm);
  }

  final location = ref.watch(locationProvider);
  if (!location.hasLocation) {
    return restaurant.distanceKm != null
        ? LocationUtils.formatDistance(restaurant.distanceKm!)
        : '--';
  }

  final road = ref.watch(cardRoadDistanceProvider((
  id: restaurant.id,
  toLat: restaurant.lat,
  toLng: restaurant.lng,
  )));

  final roadKm = road.valueOrNull;
  if (roadKm != null) return LocationUtils.formatDistance(roadKm);

  // Lần tải đầu tiên: chưa hiện số chim bay để tránh nhảy số
  if (road.isLoading && !road.hasValue) return '...';

  // OSRM tạm thời không phản hồi: hiện số ước tính (có dấu ~) và tự thử lại ngầm
  final approxKm = LocationUtils.calculateDistance(
      location.lat!, location.lng!, restaurant.lat, restaurant.lng);
  return '~${LocationUtils.formatDistance(approxKm)}';
}

class RestaurantCard extends ConsumerWidget {
  final Restaurant restaurant;
  final bool isHorizontal;
  final bool showTrending;

  const RestaurantCard({
    super.key,
    required this.restaurant,
    this.isHorizontal = true,
    this.showTrending = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Mỗi phút rebuild 1 lần để nhãn Mở cửa/Đóng tự đổi đúng giờ
    ref.watch(liveClockProvider);
    final favoriteIds = ref.watch(favoriteRestaurantIdsProvider);
    final isFav = favoriteIds.contains(restaurant.id);
    final distanceText = _resolveRestaurantDistance(ref, restaurant);

    if (!isHorizontal) {
      return _VerticalCard(
        restaurant: restaurant,
        isFav: isFav,
        showTrending: showTrending,
        distanceText: distanceText,
      );
    }

    return GestureDetector(
      onTap: () => context.push('/restaurant/${restaurant.id}'),
      child: Container(
        width: 200,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image
            ClipRRect(
              borderRadius:
              const BorderRadius.vertical(top: Radius.circular(16)),
              child: Stack(
                children: [
                  restaurant.imageUrl != null
                      ? CachedNetworkImage(
                    imageUrl: restaurant.imageUrl!,
                    width: 200,
                    height: 120,
                    fit: BoxFit.cover,
                  )
                      : Container(
                    width: 200,
                    height: 120,
                    color: AppColors.surfaceVariant,
                    child: const Icon(Icons.restaurant_rounded,
                        size: 40, color: AppColors.textHint),
                  ),

                  // Open/Close badge
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: restaurant.isOpen
                            ? AppColors.success
                            : AppColors.error,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        restaurant.isOpen ? 'Mở cửa' : 'Đóng',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),

                  // Trending badge
                  if (showTrending)
                    const Positioned(
                      top: 8,
                      right: 8,
                      child: Text('🔥', style: TextStyle(fontSize: 20)),
                    ),

                  // Favorite button
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: () {
                        ref
                            .read(userRepositoryProvider)
                            .toggleFavoriteRestaurant(restaurant.id, !isFav);
                        ref
                            .read(restaurantRepositoryProvider)
                            .trackEvent(restaurant.id,
                            isFav ? 'unfavorite' : 'favorite');
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Icon(
                          isFav
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isFav ? AppColors.error : AppColors.textHint,
                          size: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Info
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(restaurant.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          color: AppColors.accent, size: 13),
                      const SizedBox(width: 2),
                      Text(restaurant.rating.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 11)),
                      const SizedBox(width: 8),
                      const Icon(Icons.location_on_rounded,
                          color: AppColors.textHint, size: 13),
                      Text(
                        distanceText,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  if (restaurant.hashtags.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      restaurant.hashtags.take(2).join(' '),
                      style: const TextStyle(
                          color: AppColors.primary, fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerticalCard extends StatelessWidget {
  final Restaurant restaurant;
  final bool isFav;
  final bool showTrending;
  final String distanceText;

  const _VerticalCard({
    required this.restaurant,
    required this.isFav,
    required this.showTrending,
    required this.distanceText,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/restaurant/${restaurant.id}'),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
            ),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: restaurant.imageUrl != null
                  ? CachedNetworkImage(
                imageUrl: restaurant.imageUrl!,
                width: 70,
                height: 70,
                fit: BoxFit.cover,
              )
                  : Container(
                width: 70,
                height: 70,
                color: AppColors.surfaceVariant,
                child: const Icon(Icons.restaurant_rounded,
                    color: AppColors.textHint),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(restaurant.name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(restaurant.address,
                      style: const TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          color: AppColors.accent, size: 14),
                      Text(restaurant.rating.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 12)),
                      const SizedBox(width: 8),
                      const Icon(Icons.location_on_rounded,
                          color: AppColors.textHint, size: 13),
                      const SizedBox(width: 2),
                      Text(
                        distanceText,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textSecondary),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: restaurant.isOpen
                              ? AppColors.success.withOpacity(0.1)
                              : AppColors.error.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          restaurant.isOpen ? 'Mở cửa' : 'Đóng',
                          style: TextStyle(
                              color: restaurant.isOpen
                                  ? AppColors.success
                                  : AppColors.error,
                              fontSize: 11,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}