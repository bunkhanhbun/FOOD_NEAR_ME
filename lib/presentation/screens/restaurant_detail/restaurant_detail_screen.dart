import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/location_utils.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/auth_provider.dart';
import '../../providers/clock_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/map_provider.dart';
import '../../providers/restaurant_provider.dart';
import '../../widgets/restaurant_card.dart';
import 'restaurant_menu_screen.dart';

typedef ReviewMap = Map<String, dynamic>;

class RestaurantDetailScreen extends ConsumerWidget {
  final String restaurantId;
  const RestaurantDetailScreen({super.key, required this.restaurantId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final restaurantAsync = ref.watch(restaurantDetailProvider(restaurantId));
    final location = ref.watch(locationProvider);
    final mapState = ref.watch(mapProvider);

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

        final roadAsync = location.hasLocation
            ? ref.watch(cardRoadDistanceProvider((
        id: restaurant.id,
        toLat: restaurant.lat,
        toLng: restaurant.lng,
        )))
            : null;

        final double? resolvedKm =
        (mapState.selectedRestaurant?.id == restaurant.id &&
            mapState.routeDistanceKm != null)
            ? mapState.routeDistanceKm
            : (roadAsync?.valueOrNull ??
            (location.hasLocation
                ? LocationUtils.calculateDistance(
              location.lat!,
              location.lng!,
              restaurant.lat,
              restaurant.lng,
            )
                : restaurant.distanceKm));

        final distanceText = resolvedKm != null
            ? LocationUtils.formatDistance(resolvedKm)
            : '--';

        final flashDishes = restaurant.featuredDishes
            .where((d) => d.isFlashSaleActive)
            .toList();

        // Đưa món Flash Sale lên trước cho mục Thực đơn nổi bật
        final sortedDishes = [...restaurant.featuredDishes]..sort((a, b) {
          final aFlash = a.isFlashSaleActive ? 1 : 0;
          final bFlash = b.isFlashSaleActive ? 1 : 0;
          return bFlash.compareTo(aFlash);
        });

        return Scaffold(
          backgroundColor: AppColors.background,
          body: CustomScrollView(
            slivers: [
              // ── 1. Hero Image AppBar ──
              SliverAppBar(
                expandedHeight: 260,
                pinned: true,
                stretch: true,
                backgroundColor: AppColors.surface,
                leading: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: CircleAvatar(
                    backgroundColor: Colors.black.withOpacity(0.45),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 20),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [
                    StretchMode.zoomBackground,
                    StretchMode.fadeTitle,
                  ],
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      restaurant.imageUrl != null &&
                          restaurant.imageUrl!.isNotEmpty
                          ? CachedNetworkImage(
                        imageUrl: restaurant.imageUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _PlaceholderImage(),
                      )
                          : _PlaceholderImage(),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withOpacity(0.35),
                              Colors.transparent,
                              Colors.black.withOpacity(0.45),
                            ],
                            stops: const [0.0, 0.5, 1.0],
                          ),
                        ),
                      ),
                      if (flashDishes.isNotEmpty)
                        Positioned(
                          bottom: 16,
                          left: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF6B00), Color(0xFFFF2E55)],
                              ),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.25),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.bolt_rounded,
                                    color: Colors.white, size: 16),
                                const SizedBox(width: 4),
                                Text(
                                  '${flashDishes.length} món đang Flash Sale',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ).animate().fadeIn().slideX(begin: -0.15),
                        ),
                    ],
                  ),
                ),
              ),

              // ── 2. Nội dung chi tiết ──
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 24, 20, 56),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Tên quán & Badge trạng thái ──
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              restaurant.name,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                height: 1.3,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          _StatusBadge(restaurant: restaurant),
                        ],
                      ).animate().fadeIn(duration: 250.ms),

                      const SizedBox(height: 20),

                      // ── Thanh chỉ số 3 cột ──
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.divider),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _StatItem(
                                icon: Icons.star_rounded,
                                iconColor: AppColors.accent,
                                value: restaurant.rating.toStringAsFixed(1),
                                label: 'Đánh giá',
                              ),
                            ),
                            _verticalDivider(),
                            Expanded(
                              child: _StatItem(
                                icon: Icons.near_me_rounded,
                                iconColor: AppColors.primary,
                                value: distanceText,
                                label: 'Khoảng cách',
                              ),
                            ),
                            _verticalDivider(),
                            Expanded(
                              child: _StatItem(
                                icon: Icons.visibility_rounded,
                                iconColor: const Color(0xFF6366F1),
                                value: '${restaurant.viewCount}',
                                label: 'Lượt xem',
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 60.ms).slideY(begin: 0.08),

                      // ── Hashtags ──
                      if (restaurant.hashtags.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: restaurant.hashtags
                              .map(
                                (tag) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color:
                                  AppColors.primary.withOpacity(0.18),
                                ),
                              ),
                              child: Text(
                                tag.startsWith('#') ? tag : '#$tag',
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                              .toList(),
                        ),
                      ],

                      // ── Mô tả quán ──
                      if (restaurant.description?.isNotEmpty == true) ...[
                        const SizedBox(height: 20),
                        Text(
                          restaurant.description!,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14.5,
                            height: 1.65,
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // ── Thẻ thông tin liên hệ & Giờ mở cửa ──
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.divider),
                        ),
                        child: Column(
                          children: [
                            if (restaurant.address.isNotEmpty)
                              _InfoRow(
                                icon: Icons.location_on_rounded,
                                iconBg: AppColors.primary.withOpacity(0.1),
                                iconColor: AppColors.primary,
                                text: restaurant.address,
                              ),
                            if (restaurant.phone?.isNotEmpty == true)
                              _InfoRow(
                                icon: Icons.phone_in_talk_rounded,
                                iconBg: AppColors.success.withOpacity(0.12),
                                iconColor: AppColors.success,
                                text: restaurant.phone!,
                                actionLabel: 'Gọi ngay',
                                onTap: () => launchUrl(
                                    Uri.parse('tel:${restaurant.phone}')),
                              ),
                            if (restaurant.openingHours?.isNotEmpty == true)
                              _InfoRow(
                                icon: Icons.schedule_rounded,
                                iconBg:
                                const Color(0xFFF59E0B).withOpacity(0.12),
                                iconColor: const Color(0xFFD97706),
                                text: restaurant.openingHours!,
                                isLast: true,
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // ── Hàng nút thao tác nhanh ──
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Container(
                              height: 50,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.primary,
                                    AppColors.primary.withOpacity(0.82),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withOpacity(0.32),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  launchUrl(Uri.parse(
                                    'https://www.google.com/maps/dir/?api=1'
                                        '&destination=${restaurant.lat},${restaurant.lng}',
                                  ));
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: const Icon(Icons.directions_rounded),
                                label: const Text(
                                  'Chỉ đường ngay',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            flex: 2,
                            child: Consumer(
                              builder: (ctx, ref, _) {
                                final favIds =
                                ref.watch(favoriteRestaurantIdsProvider);
                                final isFav = favIds.contains(restaurantId);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    ref
                                        .read(userRepositoryProvider)
                                        .toggleFavoriteRestaurant(
                                        restaurantId, !isFav);
                                    ref
                                        .read(restaurantRepositoryProvider)
                                        .trackEvent(restaurantId,
                                        isFav ? 'unfavorite' : 'favorite');
                                  },
                                  child: AnimatedContainer(
                                    duration: 200.ms,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: isFav
                                          ? AppColors.error.withOpacity(0.1)
                                          : AppColors.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isFav
                                            ? AppColors.error
                                            : AppColors.divider,
                                        width: 1.4,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                      MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          isFav
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          color: isFav
                                              ? AppColors.error
                                              : AppColors.textSecondary,
                                          size: 20,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          isFav ? 'Đã thích' : 'Yêu thích',
                                          style: TextStyle(
                                            color: isFav
                                                ? AppColors.error
                                                : AppColors.textPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),

                      // ── 3. Thực đơn nổi bật + Nút "Xem tất cả" bên phải ──
                      if (sortedDishes.isNotEmpty) ...[
                        const SizedBox(height: 36),
                        _SectionTitle(
                          emoji: '🍽️',
                          title: 'Thực đơn nổi bật',
                          trailing: TextButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => RestaurantMenuScreen(
                                    restaurantName: restaurant.name,
                                    dishes: restaurant.featuredDishes,
                                  ),
                                ),
                              );
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.primary,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Xem tất cả (${sortedDishes.length})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                const Icon(Icons.chevron_right_rounded,
                                    size: 18),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        ...sortedDishes.take(3).toList().asMap().entries.map(
                              (entry) => _DishCard(
                            dish: entry.value,
                            index: entry.key,
                            onTap: () => showModalBottomSheet(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: Colors.white,
                              shape: const RoundedRectangleBorder(
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(24)),
                              ),
                              builder: (_) =>
                                  _DishDetailSheet(dish: entry.value),
                            ),
                          ),
                        ),
                      ],

                      // ── Khoảng tách lớn giữa Thực đơn và Đánh giá ──
                      const SizedBox(height: 44),
                      const Divider(height: 1, color: AppColors.divider),
                      const SizedBox(height: 36),

                      // ── 4. Đánh giá từ thực khách (Cuối trang, Gọn + Chọn ảnh từ máy) ──
                      _SectionTitle(
                        emoji: '⭐',
                        title: 'Đánh giá từ thực khách',
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.accent.withOpacity(0.14),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.star_rounded,
                                  color: AppColors.accent, size: 16),
                              const SizedBox(width: 3),
                              Text(
                                restaurant.rating.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: Color(0xFFB45309),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _ReviewSection(restaurantId: restaurantId),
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

  Widget _verticalDivider() {
    return Container(
      width: 1,
      height: 28,
      color: AppColors.divider,
    );
  }
}

// ── Helper Widgets ─────────────────────────────────────────

class _StatusBadge extends ConsumerWidget {
  final Restaurant restaurant;
  const _StatusBadge({required this.restaurant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Đồng hồ thời gian thực: tự đổi Đang mở <-> Đã đóng đúng giờ
    ref.watch(liveClockProvider);
    final isOpen = restaurant.isOpen;
    final color = isOpen ? AppColors.success : AppColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isOpen ? 'Đang mở' : 'Đã đóng',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _StatItem({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: iconColor, size: 18),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String emoji;
  final String title;
  final Widget? trailing;

  const _SectionTitle({
    required this.emoji,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 19)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _PlaceholderImage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary.withOpacity(0.18),
            AppColors.surfaceVariant,
          ],
        ),
      ),
      child: const Center(
        child: Icon(Icons.restaurant_rounded,
            size: 68, color: AppColors.textHint),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String text;
  final String? actionLabel;
  final VoidCallback? onTap;
  final bool isLast;

  const _InfoRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.text,
    this.actionLabel,
    this.onTap,
    this.isLast = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: iconColor, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 13.5,
                  height: 1.45,
                ),
              ),
            ),
            if (actionLabel != null) ...[
              const SizedBox(width: 8),
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.success.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DishCard extends StatelessWidget {
  final FeaturedDish dish;
  final int index;
  final VoidCallback? onTap;

  const _DishCard({
    required this.dish,
    required this.index,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSale = dish.isFlashSaleActive;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSale
              ? AppColors.flashSale.withOpacity(0.03)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSale
                ? AppColors.flashSale.withOpacity(0.35)
                : AppColors.divider,
            width: isSale ? 1.3 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: dish.imageUrl != null && dish.imageUrl!.isNotEmpty
                      ? CachedNetworkImage(
                    imageUrl: dish.imageUrl!,
                    width: 78,
                    height: 78,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => _dishFallback(),
                  )
                      : _dishFallback(),
                ),
                if (isSale)
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.flashSale,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        '⚡ SALE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dish.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                    ),
                  ),
                  if (dish.description?.isNotEmpty == true) ...[
                    const SizedBox(height: 5),
                    Text(
                      dish.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${dish.displayPrice.toStringAsFixed(0)}đ',
                        style: TextStyle(
                          color: isSale
                              ? AppColors.flashSale
                              : AppColors.primary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                        ),
                      ),
                      if (dish.salePrice != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${dish.originalPrice.toStringAsFixed(0)}đ',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            decoration: TextDecoration.lineThrough,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const Spacer(),
                      const Icon(Icons.star_rounded,
                          color: AppColors.accent, size: 14),
                      const SizedBox(width: 2),
                      Text(
                        dish.rating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textHint, size: 20),
          ],
        ),
      ),
    ).animate(delay: (index * 50).ms).fadeIn().slideY(begin: 0.08);
  }

  Widget _dishFallback() {
    return Container(
      width: 78,
      height: 78,
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.fastfood_rounded,
        color: AppColors.textHint,
        size: 28,
      ),
    );
  }
}

// ── Review Section (Gọn + Upload ảnh qua FastAPI + Xem thêm bình luận) ──

class _ReviewSection extends ConsumerStatefulWidget {
  final String restaurantId;
  const _ReviewSection({required this.restaurantId});

  @override
  ConsumerState<_ReviewSection> createState() => _ReviewSectionState();
}

class _ReviewSectionState extends ConsumerState<_ReviewSection> {
  static const int _initialReviewCount = 3;
  final _commentCtrl = TextEditingController();
  final _picker = ImagePicker();
  final List<XFile> _pickedImages = [];
  double _myRating = 5.0;
  bool _loading = false;
  bool _composerExpanded = false;
  bool _showAllReviews = false;

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final remaining = 3 - _pickedImages.length;
    if (remaining <= 0) return;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_rounded,
                    color: AppColors.primary),
                title: const Text('Chọn từ thư viện ảnh',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final files = await _picker.pickMultiImage(
                    imageQuality: 75,
                    maxWidth: 1280,
                  );
                  if (files.isNotEmpty && mounted) {
                    setState(() {
                      _pickedImages.addAll(files.take(remaining));
                    });
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt_rounded,
                    color: AppColors.primary),
                title: const Text('Chụp ảnh mới',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () async {
                  Navigator.pop(sheetCtx);
                  final file = await _picker.pickImage(
                    source: ImageSource.camera,
                    imageQuality: 75,
                    maxWidth: 1280,
                  );
                  if (file != null && mounted) {
                    setState(() {
                      _pickedImages.add(file);
                    });
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<List<String>> _uploadPickedImages() async {
    if (_pickedImages.isEmpty) return [];
    final api = ref.read(apiDataSourceProvider);
    final urls = <String>[];

    for (final img in _pickedImages) {
      final url = await api.uploadReviewImage(img.path, img.name);
      urls.add(url);
    }
    return urls;
  }

  @override
  Widget build(BuildContext context) {
    final reviewsStream = ref
        .read(restaurantRepositoryProvider)
        .watchReviews(widget.restaurantId);

    return Column(
      children: [
        // ── Khung viết đánh giá gọn nhẹ ──
        AnimatedContainer(
          duration: 220.ms,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(
                      5,
                          (i) => GestureDetector(
                        onTap: () => setState(() {
                          _myRating = i + 1.0;
                          _composerExpanded = true;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 2),
                          child: Icon(
                            i < _myRating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: AppColors.accent,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _composerExpanded = !_composerExpanded),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      _composerExpanded
                          ? Icons.expand_less_rounded
                          : Icons.edit_outlined,
                      size: 18,
                    ),
                    label: Text(
                      _composerExpanded ? 'Thu gọn' : 'Viết đánh giá',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ],
              ),

              if (_composerExpanded) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _commentCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Chia sẻ cảm nhận ngắn gọn của bạn...',
                    filled: true,
                    fillColor: AppColors.surfaceVariant.withOpacity(0.45),
                    contentPadding: const EdgeInsets.all(12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),

                // Xem trước ảnh đã chọn từ máy
                if (_pickedImages.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _pickedImages.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) => Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.file(
                              File(_pickedImages[idx].path),
                              width: 68,
                              height: 68,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 2,
                            right: 2,
                            child: GestureDetector(
                              onTap: () =>
                                  setState(() => _pickedImages.removeAt(idx)),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.close_rounded,
                                    color: Colors.white, size: 13),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 10),

                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: (_loading || _pickedImages.length >= 3)
                          ? null
                          : _pickImages,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textPrimary,
                        side: const BorderSide(color: AppColors.divider),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add_photo_alternate_outlined,
                          size: 18, color: AppColors.primary),
                      label: Text(
                        _pickedImages.isEmpty
                            ? 'Thêm ảnh'
                            : 'Ảnh (${_pickedImages.length}/3)',
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: _loading ? null : _submitReview,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _loading
                          ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2),
                      )
                          : const Text(
                        'Gửi',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ── Danh sách đánh giá gọn ──
        StreamBuilder<List<ReviewMap>>(
          stream: reviewsStream,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              );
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
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'Chưa có đánh giá nào. Hãy là người đầu tiên!',
                  style: TextStyle(
                      color: AppColors.textSecondary, fontSize: 13),
                ),
              );
            }

            final visibleReviews = _showAllReviews
                ? reviews
                : reviews.take(_initialReviewCount).toList();
            final remainingReviews = reviews.length - _initialReviewCount;

            return Column(
              children: [
                ...visibleReviews.map((r) => _ReviewCard(review: r)),
                if (remainingReviews > 0)
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _showAllReviews = !_showAllReviews),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.primary,
                    ),
                    icon: Icon(
                      _showAllReviews
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                    ),
                    label: Text(
                      _showAllReviews
                          ? 'Thu gọn bình luận'
                          : 'Xem thêm bình luận khác ($remainingReviews)',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _submitReview() async {
    if (_commentCtrl.text.trim().isEmpty) return;
    setState(() => _loading = true);
    try {
      final firebaseUser = ref.read(currentFirebaseUserProvider);
      final appUser = ref.read(currentUserProvider).valueOrNull;

      final uploadedUrls = await _uploadPickedImages();

      await ref
          .read(restaurantRepositoryProvider)
          .addReview(widget.restaurantId, {
        'rating': _myRating,
        'comment': _commentCtrl.text.trim(),
        'userName': appUser?.displayName ??
            firebaseUser?.displayName ??
            'Người dùng',
        'userPhotoUrl': firebaseUser?.photoURL,
        if (uploadedUrls.isNotEmpty) 'imageUrls': uploadedUrls,
      });

      _commentCtrl.clear();
      setState(() {
        _pickedImages.clear();
        _composerExpanded = false;
      });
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
  final ReviewMap review;
  const _ReviewCard({required this.review});

  static const _avatarColors = [
    Color(0xFFEF4444),
    Color(0xFFF97316),
    Color(0xFF10B981),
    Color(0xFF3B82F6),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rating = (review['rating'] as num?)?.toDouble() ?? 0.0;
    final userNameRaw = review['userName'] as String?;
    final userName = userNameRaw != null && userNameRaw.trim().isNotEmpty
        ? userNameRaw.trim()
        : 'Người dùng';
    final avatarColor =
    _avatarColors[userName.codeUnitAt(0) % _avatarColors.length];

    final firebaseUser = ref.watch(currentFirebaseUserProvider);
    final currentUid = firebaseUser?.uid;
    final appUser = ref.watch(currentUserProvider).valueOrNull;

    final isMine = currentUid != null && currentUid == review['userId'];
    final isAdmin = (appUser?.role.name == 'admin') ||
        (firebaseUser?.email?.toLowerCase().trim() == 'admin@foodnearme.com');
    final canDelete = isMine || isAdmin;

    final imageUrls = (review['imageUrls'] as List?)
        ?.map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList() ??
        const <String>[];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isMine
              ? AppColors.primary.withOpacity(0.28)
              : AppColors.divider,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: avatarColor.withOpacity(0.15),
                child: Text(
                  userName[0].toUpperCase(),
                  style: TextStyle(
                    color: avatarColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(
                        5,
                            (i) => Icon(
                          i < rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: AppColors.accent,
                          size: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (canDelete)
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.more_horiz_rounded, size: 18),
                  onSelected: (value) {
                    if (value == 'edit') {
                      _showEditReviewDialog(context, ref);
                    } else if (value == 'delete') {
                      _confirmDeleteReview(context, ref);
                    }
                  },
                  itemBuilder: (_) => [
                    if (isMine)
                      const PopupMenuItem(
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
                          const Icon(Icons.delete_rounded,
                              size: 18, color: AppColors.error),
                          const SizedBox(width: 8),
                          Text(
                            isMine ? 'Xóa đánh giá' : 'Xóa đánh giá (Admin)',
                            style: const TextStyle(color: AppColors.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            review['comment'] as String? ?? '',
            style: const TextStyle(height: 1.45, fontSize: 13),
          ),
          if (imageUrls.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: imageUrls.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, idx) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: imageUrls[idx],
                    width: 64,
                    height: 64,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ],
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
      initialChildSize: 0.62,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (_, ctrl) => ListView(
        controller: ctrl,
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.divider,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (dish.imageUrl != null && dish.imageUrl!.isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: CachedNetworkImage(
                imageUrl: dish.imageUrl!,
                height: 210,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
          const SizedBox(height: 16),

          Text(dish.name,
              style:
              const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),

          if (dish.isFlashSaleActive)
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF6B00), Color(0xFFFF2E55)],
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('⚡ Flash Sale đang diễn ra!',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ),
            ),

          const SizedBox(height: 12),

          Row(
            children: [
              Text(
                '${dish.displayPrice.toStringAsFixed(0)}đ',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: dish.isFlashSaleActive
                      ? AppColors.flashSale
                      : AppColors.primary,
                ),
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

          const SizedBox(height: 14),

          if (dish.description?.isNotEmpty == true) ...[
            const Text('Mô tả món ăn',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 6),
            Text(dish.description!,
                style: const TextStyle(
                    color: AppColors.textSecondary, height: 1.6)),
          ],

          const SizedBox(height: 16),

          Row(
            children: [
              const Icon(Icons.star_rounded, color: AppColors.accent),
              const SizedBox(width: 6),
              Text(
                dish.rating.toStringAsFixed(1),
                style:
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
              ),
              const SizedBox(width: 6),
              Text('(${dish.reviewCount} đánh giá)',
                  style: const TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        ],
      ),
    );
  }
}