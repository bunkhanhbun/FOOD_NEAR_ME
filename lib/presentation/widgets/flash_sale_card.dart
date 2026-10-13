import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../domain/entities/restaurant.dart';

class FlashSaleCard extends StatefulWidget {
  final FeaturedDish dish;
  final String? restaurantId;
  final String? restaurantName;

  const FlashSaleCard({
    super.key,
    required this.dish,
    this.restaurantId,
    this.restaurantName,
  });

  @override
  State<FlashSaleCard> createState() => _FlashSaleCardState();
}

class _FlashSaleCardState extends State<FlashSaleCard> {
  Timer? _timer;
  Duration _remaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _startCountdown();
  }

  @override
  void didUpdateWidget(covariant FlashSaleCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dish.flashSaleEnd != widget.dish.flashSaleEnd ||
        oldWidget.dish.isFlashSale != widget.dish.isFlashSale) {
      _startCountdown();
    }
  }

  void _startCountdown() {
    _timer?.cancel();

    if (widget.dish.flashSaleEnd == null) {
      setState(() => _remaining = Duration.zero);
      return;
    }

    _remaining = widget.dish.flashSaleEnd!.difference(DateTime.now());
    if (_remaining.isNegative) _remaining = Duration.zero;

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _remaining = widget.dish.flashSaleEnd!.difference(DateTime.now());
        if (_remaining.isNegative) {
          _remaining = Duration.zero;
          _timer?.cancel();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String get _countdown {
    if (_remaining == Duration.zero) return 'Hết hạn';
    final h = _remaining.inHours;
    final m = _remaining.inMinutes % 60;
    final s = _remaining.inSeconds % 60;
    return '${h.toString().padLeft(2, '0')}:'
        '${m.toString().padLeft(2, '0')}:'
        '${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    // ✅ Không hiện nếu flash sale đã hết hoặc bị tắt
    if (!widget.dish.isFlashSaleActive) return const SizedBox();

    return GestureDetector(
      onTap: widget.restaurantId != null
          ? () => context.push('/restaurant/${widget.restaurantId}')
          : null,
      child: Container(
        width: 170,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: AppColors.flashSale.withOpacity(0.3)),
          boxShadow: [
            BoxShadow(
              color: AppColors.flashSale.withOpacity(0.08),
              blurRadius: 8,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 10, vertical: 5),
              decoration: const BoxDecoration(
                color: AppColors.flashSale,
                borderRadius: BorderRadius.vertical(
                    top: Radius.circular(16)),
              ),
              child: Row(
                mainAxisAlignment:
                MainAxisAlignment.spaceBetween,
                children: [
                  const Text('⚡ Flash Sale',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                  Text(_countdown,
                      style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 10)),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Ảnh món
                  if (widget.dish.imageUrl != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        widget.dish.imageUrl!,
                        height: 60,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                        const SizedBox(),
                      ),
                    ),

                  const SizedBox(height: 6),

                  // Tên món
                  Text(widget.dish.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),

                  // ✅ Tên quán
                  if (widget.restaurantName != null)
                    Text(
                      '🏪 ${widget.restaurantName}',
                      style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),

                  const SizedBox(height: 4),

                  // Giá
                  Text(
                    '${widget.dish.displayPrice.toStringAsFixed(0)}đ',
                    style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 15),
                  ),
                  if (widget.dish.salePrice != null)
                    Text(
                      '${widget.dish.originalPrice.toStringAsFixed(0)}đ',
                      style: const TextStyle(
                        color: AppColors.textHint,
                        decoration: TextDecoration.lineThrough,
                        fontSize: 11,
                      ),
                    ),
                  if (widget.dish.discountPercent > 0)
                    Container(
                      margin: const EdgeInsets.only(top: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.flashSale.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '-${widget.dish.discountPercent.toStringAsFixed(0)}%',
                        style: const TextStyle(
                            color: AppColors.flashSale,
                            fontSize: 11,
                            fontWeight: FontWeight.w700),
                      ),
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