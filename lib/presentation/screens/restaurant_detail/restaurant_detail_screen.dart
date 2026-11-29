import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/location_utils.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/restaurant_provider.dart';
import 'package:go_router/go_router.dart';

class RestaurantDetailScreen extends ConsumerWidget {
  final String restaurantId;
  const RestaurantDetailScreen({super.key, required this.restaurantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restaurantAsync =
    ref.watch(restaurantDetailProvider(restaurantId));
    final location = ref.watch(locationProvider);

    return restaurantAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Lỗi: $e')),
      ),
      data: (restaurant) {
        if (restaurant == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Không tìm thấy quán')),
          );
        }
        // Ghi nhận lượt xem (1 lần cho mỗi quán)
        ref.watch(restaurantViewTrackerProvider(restaurantId));

        return Scaffold(
          body: CustomScrollView(
            slivers: [
              // ── Hero Image AppBar ──────────────
              SliverAppBar(
                expandedHeight: 250,
                pinned: true,
                flexibleSpace: FlexibleSpaceBar(
                  background: restaurant.imageUrl != null
                      ? CachedNetworkImage(
                    imageUrl: restaurant.imageUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) =>
                        _PlaceholderImage(),
                  )
                      : _PlaceholderImage(),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Tên + Status ──────────
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              restaurant.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: restaurant.isOpen
                                  ? AppColors.success.withOpacity(0.1)
                                  : AppColors.error.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              restaurant.isOpen
                                  ? '🟢 Đang mở'
                                  : '🔴 Đã đóng',
                              style: TextStyle(
                                color: restaurant.isOpen
                                    ? AppColors.success
                                    : AppColors.error,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // ── Rating + Distance ──────
                      Row(
                        children: [
                          const Icon(Icons.star_rounded,
                              color: AppColors.accent, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            restaurant.rating.toStringAsFixed(1),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(width: 16),
                          const Icon(Icons.location_on_rounded,
                              color: AppColors.primary, size: 18),
                          const SizedBox(width: 4),
                          Text(
                            location.hasLocation
                                ? LocationUtils.formatDistance(
                              LocationUtils.calculateDistance(
                                location.lat!,
                                location.lng!,
                                restaurant.lat,
                                restaurant.lng,
                              ),
                            )
                                : '--',
                            style: const TextStyle(
                                color: AppColors.textSecondary),
                          ),
                          const SizedBox(width: 16),
                          const Icon(Icons.remove_red_eye_outlined,
                              color: AppColors.textHint, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            '${restaurant.viewCount} lượt xem',
                            style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // ── Hashtags ───────────────
                      if (restaurant.hashtags.isNotEmpty)
                        Wrap(
                          spacing: 6,
                          children: restaurant.hashtags
                              .map((tag) => Chip(
                            label: Text(tag,
                                style: const TextStyle(
                                    fontSize: 11)),
                            backgroundColor: AppColors
                                .primary
                                .withOpacity(0.08),
                            labelStyle: const TextStyle(
                                color: AppColors.primary),
                            padding: EdgeInsets.zero,
                            materialTapTargetSize:
                            MaterialTapTargetSize
                                .shrinkWrap,
                          ))
                              .toList(),
                        ),

                      if (restaurant.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 12),
                        Text(
                          restaurant.description!,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            height: 1.6,
                          ),
                        ),
                      ],



                      const SizedBox(height: 16),
                      const Divider(),
                      const SizedBox(height: 12),

                      // ── Info ───────────────────
                      if (restaurant.address.isNotEmpty)
                        _InfoRow(
                          icon: Icons.location_on_rounded,
                          text: restaurant.address,
                        ),
                      if (restaurant.phone?.isNotEmpty == true)
                        _InfoRow(
                          icon: Icons.phone_rounded,
                          text: restaurant.phone!,
                          onTap: () => launchUrl(
                              Uri.parse('tel:${restaurant.phone}')),
                        ),
                      if (restaurant.openingHours?.isNotEmpty == true)
                        _InfoRow(
                          icon: Icons.access_time_rounded,
                          text: restaurant.openingHours!,
                        ),

                      const SizedBox(height: 20),

                      // ── Action Buttons ─────────
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                // Mở Google Maps
                                launchUrl(Uri.parse(
                                  'https://www.google.com/maps/dir/?api=1'
                                      '&destination=${restaurant.lat},${restaurant.lng}',
                                ));
                              },
                              icon: const Icon(Icons.directions_rounded),
                              label: const Text('Chỉ đường'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Favorite button
                          Consumer(
                            builder: (ctx, ref, _) {
                              final favIds = ref.watch(
                                  favoriteRestaurantIdsProvider);
                              final isFav =
                              favIds.contains(restaurantId);
                              return OutlinedButton.icon(
                                onPressed: () {
                                  ref
                                      .read(userRepositoryProvider)
                                      .toggleFavoriteRestaurant(
                                      restaurantId, !isFav);
                                  ref
                                      .read(restaurantRepositoryProvider)
                                      .trackEvent(restaurantId,
                                      isFav ? 'unfavorite' : 'favorite');
                                },
                                icon: Icon(
                                  isFav
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: AppColors.error,
                                ),
                                label: Text(
                                  isFav ? 'Đã thích' : 'Yêu thích',
                                  style: const TextStyle(
                                      color: AppColors.error),
                                ),
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                      color: AppColors.error),
                                ),
                              );
                            },
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),

                      // ── Featured Dishes ────────
                      if (restaurant.featuredDishes.isNotEmpty) ...[
                        const Text(
                          '🍽️ Món tiêu biểu',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),

                        ...restaurant.featuredDishes
                            .map(
                              (dish) => _DishCard(
                            dish: dish,
                            onTap: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                              ),
                              builder: (_) => _DishDetailSheet(dish: dish),
                            ),
                          ),
                        )
                            .toList(),
                      ],

                      const SizedBox(height: 24),

                      // ── Đánh giá quán ────────────
                      const Text(
                        '⭐ Đánh giá quán',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),

                      _ReviewSection(restaurantId: restaurantId),

                      const SizedBox(height: 24),

                      // ── Mini Map ───────────────
                      const Text(
                        '📍 Vị trí trên bản đồ',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 200,
                          child: FlutterMap(
                            options: MapOptions(
                              initialCenter: LatLng(
                                  restaurant.lat, restaurant.lng),
                              initialZoom: 15,
                            ),
                            children: [
                              TileLayer(
                                urlTemplate:
                                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                userAgentPackageName:
                                'com.foodnearme.app',
                              ),
                              MarkerLayer(
                                markers: [
                                  Marker(
                                    point: LatLng(
                                        restaurant.lat, restaurant.lng),
                                    width: 40,
                                    height: 40,
                                    child: const Icon(
                                      Icons.location_pin,
                                      color: AppColors.primary,
                                      size: 40,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ── Helper Widgets ─────────────────────────────────────────

class _PlaceholderImage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceVariant,
      child: const Center(
        child: Icon(Icons.restaurant_rounded,
            size: 64, color: AppColors.textHint),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  const _InfoRow({required this.icon, required this.text, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: onTap != null
                      ? AppColors.primary
                      : AppColors.textPrimary,
                  decoration: onTap != null
                      ? TextDecoration.underline
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DishCard extends StatelessWidget {
  final FeaturedDish dish;
  final VoidCallback? onTap;

  const _DishCard({
    required this.dish,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: dish.isFlashSaleActive
                ? AppColors.flashSale.withOpacity(0.3)
                : AppColors.divider,
          ),
        ),
        child: Row(
          children: [
            if (dish.imageUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: dish.imageUrl!,
                  width: 60,
                  height: 60,
                  fit: BoxFit.cover,
                ),
              )
            else
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.fastfood_rounded,
                  color: AppColors.textHint,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          dish.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (dish.isFlashSaleActive)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.flashSale,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            '⚡ Sale',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),

                  if (dish.description?.isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Text(
                      dish.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],

                  const SizedBox(height: 4),

                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: AppColors.accent,
                        size: 14,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        dish.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '(${dish.reviewCount})',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textHint,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 4),

                  Row(
                    children: [
                      Text(
                        '${dish.displayPrice.toStringAsFixed(0)}đ',
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (dish.salePrice != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${dish.originalPrice.toStringAsFixed(0)}đ',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            decoration: TextDecoration.lineThrough,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn().slideY(begin: 0.1);
  }
}

class _ReviewSection extends ConsumerStatefulWidget {
  final String restaurantId;
  const _ReviewSection({required this.restaurantId});

  @override
  ConsumerState<_ReviewSection> createState() =>
      _ReviewSectionState();
}

class _ReviewSectionState
    extends ConsumerState<_ReviewSection> {
  final _commentCtrl = TextEditingController();
  double _myRating   = 5.0;
  bool _loading      = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Stream real-time từ Firestore
    final reviewsStream = ref
        .read(restaurantRepositoryProvider)
        .watchReviews(widget.restaurantId);

    return Column(
      children: [
        // Form đánh giá
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Viết đánh giá của bạn',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: List.generate(
                  5,
                      (i) => GestureDetector(
                    onTap: () =>
                        setState(() => _myRating = i + 1.0),
                    child: Icon(
                      i < _myRating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppColors.accent,
                      size: 32,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Chia sẻ trải nghiệm của bạn...',
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _loading ? null : _submitReview,
                  child: _loading
                      ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2))
                      : const Text('Gửi đánh giá'),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ✅ Real-time reviews từ Firestore
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: reviewsStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const CircularProgressIndicator();
            }

            if (snapshot.hasError) {
              return Text(
                'Lỗi review: ${snapshot.error}',
                style: const TextStyle(color: Colors.red),
              );
            }

            final reviews = snapshot.data ?? [];

            if (reviews.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Chưa có đánh giá nào',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              );
            }

            return Column(
              children: reviews
                  .map((r) => _ReviewCard(review: r))
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Future<void> _submitReview() async {
    if (_commentCtrl.text.isEmpty) return;
    setState(() => _loading = true);
    try {
      final firebaseUser = ref.read(currentFirebaseUserProvider);
      final appUser = ref.read(currentUserProvider).valueOrNull;
      await ref
          .read(restaurantRepositoryProvider)
          .addReview(widget.restaurantId, {
        'rating': _myRating,
        'comment': _commentCtrl.text.trim(),
        'userName': appUser?.displayName ??
            firebaseUser?.displayName ??
            'Người dùng',
        'userPhotoUrl': firebaseUser?.photoURL,
      });
      _commentCtrl.clear();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Cảm ơn đánh giá của bạn!'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
}

class _ReviewCard extends ConsumerWidget {
  final Map<String, dynamic> review;
  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rating = (review['rating'] as num?)?.toDouble() ?? 0.0;
    final userNameRaw = review['userName'] as String?;
    final userName = userNameRaw != null && userNameRaw.trim().isNotEmpty
        ? userNameRaw.trim()
        : 'Người dùng';
    final currentUid = ref.watch(currentFirebaseUserProvider)?.uid;
    final isMine = currentUid != null && currentUid == review['userId'];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.primary.withOpacity(0.2),
                child: Text(
                  userName[0].toUpperCase(),
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      userName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Row(
                      children: List.generate(
                        5,
                            (i) => Icon(
                          i < rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: AppColors.accent,
                          size: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (isMine)
                PopupMenuButton<String>(
                  icon: const Icon(Icons.more_horiz_rounded),
                  onSelected: (value) {
                    if (value == 'edit') {
                      _showEditReviewDialog(context, ref);
                    } else if (value == 'delete') {
                      _confirmDeleteReview(context, ref);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_rounded, size: 18),
                          SizedBox(width: 8),
                          Text('Sửa đánh giá'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_rounded,
                              size: 18, color: AppColors.error),
                          SizedBox(width: 8),
                          Text('Xóa đánh giá',
                              style: TextStyle(color: AppColors.error)),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            review['comment'] as String? ?? '',
            style: const TextStyle(height: 1.5),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditReviewDialog(
      BuildContext context,
      WidgetRef ref,
      ) async {
    final commentCtrl = TextEditingController(
      text: review['comment'] as String? ?? '',
    );
    double rating = (review['rating'] as num?)?.toDouble() ?? 5.0;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Sửa đánh giá'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: List.generate(
                  5,
                      (i) => GestureDetector(
                    onTap: () => setState(() => rating = i + 1.0),
                    child: Icon(
                      i < rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppColors.accent,
                      size: 30,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: commentCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Nội dung đánh giá',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            ElevatedButton(
              onPressed: () async {
                final text = commentCtrl.text.trim();
                if (text.isEmpty) return;
                try {
                  await ref.read(restaurantRepositoryProvider).updateReview(
                    review['id'] as String,
                    {
                      'rating': rating,
                      'comment': text,
                    },
                  );
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Đã sửa đánh giá'),
                        backgroundColor: AppColors.success,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Không sửa được đánh giá: $e')),
                    );
                  }
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteReview(
      BuildContext context,
      WidgetRef ref,
      ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa đánh giá?'),
        content: const Text('Bạn có chắc muốn xóa đánh giá này không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await ref
          .read(restaurantRepositoryProvider)
          .deleteReview(review['id'] as String);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã xóa đánh giá'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không xóa được đánh giá: $e')),
        );
      }
    }
  }
}
// ── Dish Detail Sheet ──────────────────────────────────────
class _DishDetailSheet extends StatelessWidget {
  final FeaturedDish dish;
  const _DishDetailSheet({required this.dish});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (_, ctrl) => ListView(
        controller: ctrl,
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Ảnh
          if (dish.imageUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                dish.imageUrl!,
                height: 200,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 16),

          // Tên
          Text(dish.name,
              style: const TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),

          // Flash badge
          if (dish.isFlashSaleActive)
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.flashSale,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text('⚡ Flash Sale đang diễn ra!',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700)),
            ),

          const SizedBox(height: 12),

          // Giá
          Row(
            children: [
              Text(
                '${dish.displayPrice.toStringAsFixed(0)}đ',
                style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary),
              ),
              if (dish.salePrice != null) ...[
                const SizedBox(width: 12),
                Text(
                  '${dish.originalPrice.toStringAsFixed(0)}đ',
                  style: const TextStyle(
                    color: AppColors.textHint,
                    decoration: TextDecoration.lineThrough,
                    fontSize: 16,
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),

          // Mô tả
          if (dish.description?.isNotEmpty == true) ...[
            const Text('Mô tả',
                style: TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            Text(dish.description!,
                style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.6)),
          ],

          const SizedBox(height: 16),

          // Rating
          Row(
            children: [
              const Icon(Icons.star_rounded,
                  color: AppColors.accent),
              const SizedBox(width: 6),
              Text(
                dish.rating.toStringAsFixed(1),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(width: 6),
              Text('(${dish.reviewCount} đánh giá)',
                  style: const TextStyle(
                      color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}