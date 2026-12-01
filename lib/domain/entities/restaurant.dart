import '../../core/utils/opening_hours_utils.dart';

class Restaurant {
  final String id;
  final String name;
  final String address;
  final double lat;
  final double lng;
  final String category;
  final String? imageUrl;
  final double rating;
  final int viewCount;
  final int favoriteCount;
  /// Cờ is_open lưu trong DB: chỉ dùng làm dự phòng khi quán chưa có giờ mở cửa hợp lệ.
  final bool _storedIsOpen;
  final String? openingHours;
  final String? phone;
  final List<String> hashtags;
  final List<FeaturedDish> featuredDishes;
  final String source; // "overpass" | "manual"
  final String? placeId;
  final String? description;
  // Tính toán động
  double? distanceKm;
  bool isFavorited;
  double? score;
  List<String> reasons = [];

  Restaurant({
    required this.id,
    required this.name,
    required this.address,
    required this.lat,
    required this.lng,
    required this.category,
    this.imageUrl,
    required this.rating,
    required this.viewCount,
    required this.favoriteCount,
    required bool isOpen,
    this.openingHours,
    this.phone,
    required this.hashtags,
    required this.featuredDishes,
    required this.source,
    this.placeId,
    this.distanceKm,
    this.isFavorited = false,
    this.description,
  }) : _storedIsOpen = isOpen;

  /// Trạng thái mở/đóng tính theo GIỜ HIỆN TẠI + khung giờ mở cửa của quán
  /// (không còn phụ thuộc cờ is_open lưu sẵn trong DB nên luôn đúng theo thời gian thực).
  bool get isOpen => OpeningHoursUtils.isOpenNow(
    openingHours: openingHours,
    fallbackIsOpen: _storedIsOpen,
  );

  Restaurant copyWith({
    double? distanceKm,
    bool? isFavorited,
    int? viewCount,
    int? favoriteCount,
  }) =>
      Restaurant(
        id: id,
        name: name,
        address: address,
        lat: lat,
        lng: lng,
        category: category,
        imageUrl: imageUrl,
        rating: rating,
        viewCount: viewCount ?? this.viewCount,
        favoriteCount: favoriteCount ?? this.favoriteCount,
        isOpen: _storedIsOpen,
        openingHours: openingHours,
        phone: phone,
        hashtags: hashtags,
        featuredDishes: featuredDishes,
        source: source,
        placeId: placeId,
        distanceKm: distanceKm ?? this.distanceKm,
        isFavorited: isFavorited ?? this.isFavorited,
        description: description,
      );
}

class FeaturedDish {
  final String id;
  final String name;
  final double originalPrice;
  final double? salePrice;
  final String? imageUrl;
  final String category;
  final bool isFlashSale;
  final DateTime? flashSaleEnd;
  // ✅ Thêm mới
  final String? description;
  final double rating;
  final int reviewCount;

  const FeaturedDish({
    required this.id,
    required this.name,
    required this.originalPrice,
    this.salePrice,
    this.imageUrl,
    required this.category,
    required this.isFlashSale,
    this.flashSaleEnd,
    this.description,
    this.rating = 0.0,
    this.reviewCount = 0,
  });

  double get displayPrice => salePrice ?? originalPrice;

  double get discountPercent {
    if (salePrice == null || originalPrice == 0) return 0;
    return ((originalPrice - salePrice!) / originalPrice * 100);
  }

  bool get isFlashSaleActive {
    if (!isFlashSale) return false;
    if (flashSaleEnd == null) return true;
    return DateTime.now().isBefore(flashSaleEnd!);
  }
}