import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_colors.dart';
import '../../../domain/entities/restaurant.dart';
import '../../providers/restaurant_provider.dart';
import '../../providers/search_history_provider.dart';
import '../../widgets/flash_sale_card.dart';
import '../../widgets/restaurant_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctrl = TextEditingController();
  Timer? _saveTimer;

  // Lưu từ khóa vào lịch sử khi người dùng ngừng gõ 1,5 giây
  void _scheduleSave(String value) {
    _saveTimer?.cancel();
    final q = value.trim();
    if (q.length < 2) return;
    _saveTimer = Timer(const Duration(milliseconds: 1500), () {
      ref.read(searchHistoryProvider.notifier).add(q);
    });
  }

  void _saveNow(String value) {
    _saveTimer?.cancel();
    ref.read(searchHistoryProvider.notifier).add(value);
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(searchResultsProvider);
    final dishResults = ref.watch(searchDishResultsProvider);
    final flashSales = ref.watch(flashSaleWithRestaurantProvider);
    final query = ref.watch(searchQueryProvider);
    final history = ref.watch(searchHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Container(
          height: 44,
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceVariant,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                color: AppColors.textHint,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Tìm quán ăn, món ăn...',
                    border: InputBorder.none,
                    isDense: true,
                  ),
                  onChanged: (v) {
                    setState(() {});
                    ref.read(searchQueryProvider.notifier).state = v.trim();
                    _scheduleSave(v);
                  },
                  onSubmitted: (v) {
                    ref.read(searchQueryProvider.notifier).state = v.trim();
                    _saveNow(v);
                  },
                ),
              ),
              if (_ctrl.text.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    _saveTimer?.cancel();
                    _ctrl.clear();
                    setState(() {});
                    ref.read(searchQueryProvider.notifier).state = '';
                  },
                  child: const Icon(
                    Icons.close_rounded,
                    color: AppColors.textHint,
                  ),
                ),
            ],
          ),
        ),
      ),
      body: query.isEmpty
          ? _HistorySection(
        history: history,
        flashSales: flashSales,
        onTap: (q) {
          _ctrl.text = q;
          _ctrl.selection = TextSelection.collapsed(offset: q.length);
          ref.read(searchQueryProvider.notifier).state = q;
          _saveNow(q);
          setState(() {});
        },
        onRemove: (q) =>
            ref.read(searchHistoryProvider.notifier).remove(q),
        onClear: () => ref.read(searchHistoryProvider.notifier).clear(),
      )
          : Column(
        children: [
          Expanded(
            child: results.when(
              data: (restaurants) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // ── Quán ăn ─────────
                  if (restaurants.isNotEmpty) ...[
                    const Text(
                      '🏪 Quán ăn',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...restaurants.map(
                          (r) => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: RestaurantCard(
                          restaurant: r,
                          isHorizontal: false,
                        ),
                      ),
                    ),
                  ],

                  // ── Món ăn ─────────
                  dishResults.when(
                    data: (dishes) {
                      if (dishes.isEmpty) {
                        return restaurants.isEmpty
                            ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(40),
                            child: Text(
                              'Không tìm thấy kết quả',
                            ),
                          ),
                        )
                            : const SizedBox();
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (restaurants.isNotEmpty)
                            const SizedBox(height: 20),
                          const Text(
                            '🍽️ Món ăn',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ...dishes.map(
                                (item) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: _SearchDishCard(
                                dish: item.dish,
                                restaurantId: item.restaurantId,
                                restaurantName: item.restaurantName,
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                    loading: () => const SizedBox(),
                    error: (_, __) => const SizedBox(),
                  ),
                ],
              ),
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (e, _) => Center(child: Text('$e')),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchDishCard extends StatelessWidget {
  final FeaturedDish dish;
  final String restaurantId;
  final String restaurantName;

  const _SearchDishCard({
    required this.dish,
    required this.restaurantId,
    required this.restaurantName,
  });

  @override
  Widget build(BuildContext context) {
    final isFlashSale = dish.isFlashSaleActive;
    final imageUrl = dish.imageUrl;

    return GestureDetector(
      onTap: () => context.push('/restaurant/$restaurantId'),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isFlashSale
                ? AppColors.flashSale.withOpacity(0.35)
                : AppColors.divider,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: imageUrl != null && imageUrl.isNotEmpty
                  ? Image.network(
                imageUrl,
                width: 86,
                height: 86,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _dishPlaceholder(),
              )
                  : _dishPlaceholder(),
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
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isFlashSale)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.flashSale.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            '⚡ Sale',
                            style: TextStyle(
                              color: AppColors.flashSale,
                              fontWeight: FontWeight.w800,
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '🏪 $restaurantName',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if ((dish.description ?? '').isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      dish.description!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '${dish.displayPrice.toStringAsFixed(0)}đ',
                        style: TextStyle(
                          color: isFlashSale
                              ? AppColors.flashSale
                              : AppColors.primary,
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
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
    );
  }

  Widget _dishPlaceholder() {
    return Container(
      width: 86,
      height: 86,
      color: AppColors.surfaceVariant,
      child: const Icon(
        Icons.restaurant_menu_rounded,
        color: AppColors.textHint,
      ),
    );
  }
}

class _HistorySection extends StatefulWidget {
  final List<String> history;
  final void Function(String) onTap;
  final void Function(String) onRemove;
  final VoidCallback onClear;
  final AsyncValue<
      List<
          ({
          FeaturedDish dish,
          String restaurantId,
          String restaurantName
          })>> flashSales;

  const _HistorySection({
    required this.history,
    required this.onTap,
    required this.onRemove,
    required this.onClear,
    required this.flashSales,
  });

  @override
  State<_HistorySection> createState() => _HistorySectionState();
}

class _HistorySectionState extends State<_HistorySection> {
  static const _collapsedCount = 3;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final history = widget.history;
    final visible =
    _expanded ? history : history.take(_collapsedCount).toList();
    final hiddenCount = history.length - _collapsedCount;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (history.isNotEmpty) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Lịch sử tìm kiếm',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              TextButton(
                onPressed: widget.onClear,
                child: const Text('Xoá tất cả',
                    style: TextStyle(color: AppColors.error)),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: Column(
              children: visible
                  .map((q) => ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history_rounded,
                    color: AppColors.textHint),
                title: Text(q,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: IconButton(
                  icon: const Icon(Icons.close_rounded,
                      size: 18, color: AppColors.textHint),
                  onPressed: () => widget.onRemove(q),
                ),
                onTap: () => widget.onTap(q),
              ))
                  .toList(),
            ),
          ),
          if (hiddenCount > 0)
            TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded),
              label: Text(_expanded
                  ? 'Thu gọn'
                  : 'Xem thêm lịch sử ($hiddenCount)'),
            ),
        ] else
          const Center(
            child: Padding(
              padding: EdgeInsets.all(40),
              child: Text('Chưa có lịch sử tìm kiếm',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
          ),

        const SizedBox(height: 20),
        const Text('Từ khoá phổ biến',
            style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            'Phở',
            'Bún',
            'Cơm',
            'Bánh mì',
            'Trà sữa',
            'Lẩu',
            'Bún chả',
            'Bánh xèo'
          ]
              .map((tag) => GestureDetector(
            onTap: () => widget.onTap(tag),
            child: Chip(label: Text(tag)),
          ))
              .toList(),
        ),

        const SizedBox(height: 24),

        const Text(
          '⚡ Món đang Flash Sale',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),

        const SizedBox(height: 12),

        widget.flashSales.when(
          data: (items) => items.isEmpty
              ? const Text(
            'Chưa có Flash Sale',
            style: TextStyle(
              color: AppColors.textSecondary,
            ),
          )
              : SizedBox(
            height: 220,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => FlashSaleCard(
                dish: items[i].dish,
                restaurantId: items[i].restaurantId,
                restaurantName: items[i].restaurantName,
              ),
            ),
          ),
          loading: () => const SizedBox(),
          error: (_, __) => const SizedBox(),
        ),
      ],
    );
  }
}