import '../../domain/entities/restaurant.dart';

class RestaurantModel extends Restaurant {
  RestaurantModel({
    required super.id,
    required super.name,
    required super.address,
    required super.lat,
    required super.lng,
    required super.category,
    super.imageUrl,
    super.description,
    required super.rating,
    required super.viewCount,
    required super.favoriteCount,
    required super.isOpen,
    super.openingHours,
    super.phone,
    required super.hashtags,
    required super.featuredDishes,
    required super.source,
    super.placeId,
    super.distanceKm,
    super.isFavorited,
  });

  factory RestaurantModel.fromFirestore(
      Map<String, dynamic> map, String docId) =>
      RestaurantModel(
        id: docId,
        name: map['name'] as String? ?? '',
        address: map['address'] as String? ?? '',
        lat: (map['lat'] as num?)?.toDouble() ?? 0.0,
        lng: (map['lng'] as num?)?.toDouble() ?? 0.0,
        category: map['category'] as String? ?? 'other',
        imageUrl: map['imageUrl'] as String?,
        description: map['description'] as String?,
        rating: (map['rating'] as num?)?.toDouble() ?? 0.0,
        viewCount: (map['view_count'] as num?)?.toInt() ?? 0,
        favoriteCount: (map['favorite_count'] as num?)?.toInt() ?? 0,
        isOpen: map['is_open'] as bool? ?? true,
        openingHours: map['opening_hours'] as String?,
        phone: map['phone'] as String?,
        hashtags: List<String>.from(map['hashtags'] as List? ?? []),
        featuredDishes: (map['featured_dishes'] as List<dynamic>?)
            ?.map((d) => FeaturedDishModel.fromMap(
            Map<String, dynamic>.from(d as Map)))
            .toList() ??
            [],
        source: map['source'] as String? ?? 'manual',
        placeId: map['place_id'] as String?,
      );

  /// Tạo từ Overpass API (OpenStreetMap)
  factory RestaurantModel.fromOverpass(Map<String, dynamic> json) {
    final tags = Map<String, dynamic>.from(
        json['tags'] as Map? ?? {});
    return RestaurantModel(
      id: 'osm_${json['id']}',
      name: tags['name'] as String? ?? 'Quán ăn',
      address: _buildAddress(tags),
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lon'] as num?)?.toDouble() ?? 0.0,
      category: _mapCategory(tags),
      imageUrl: null,
      description: null,
      rating: 0.0,
      viewCount: 0,
      favoriteCount: 0,
      isOpen: _checkIsOpen(tags),
      openingHours: tags['opening_hours'] as String?,
      phone: tags['phone'] as String? ?? tags['contact:phone'] as String?,
      hashtags: [],
      featuredDishes: [],
      source: 'overpass',
      placeId: json['id']?.toString(),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'name': name,
    'address': address,
    'lat': lat,
    'lng': lng,
    'category': category,
    'imageUrl': imageUrl,
    'description': description,
    'rating': rating,
    'view_count': viewCount,
    'favorite_count': favoriteCount,
    'is_open': isOpen,
    'opening_hours': openingHours,
    'phone': phone,
    'hashtags': hashtags,
    'featured_dishes': featuredDishes
        .map((d) => FeaturedDishModel.fromEntity(d).toMap())
        .toList(),
    'source': source,
    'place_id': placeId,
  };

  static String _buildAddress(Map<String, dynamic> tags) {
    final parts = <String>[];
    if (tags['addr:housenumber'] != null) {
      parts.add(tags['addr:housenumber'] as String);
    }
    if (tags['addr:street'] != null) {
      parts.add(tags['addr:street'] as String);
    }
    if (tags['addr:city'] != null) {
      parts.add(tags['addr:city'] as String);
    }
    return parts.isEmpty ? 'Địa chỉ chưa cập nhật' : parts.join(', ');
  }

  static String _mapCategory(Map<String, dynamic> tags) {
    final cuisine = tags['cuisine'] as String? ?? '';
    final amenity = tags['amenity'] as String? ?? '';
    if (cuisine.contains('pho') || cuisine.contains('noodle')) {
      return 'bun';
    }
    if (cuisine.contains('coffee') || cuisine.contains('tea')) {
      return 'trasua';
    }
    if (amenity == 'fast_food') return 'anvat';
    return 'com';
  }

  static bool _checkIsOpen(Map<String, dynamic> tags) {
    final hours = tags['opening_hours'] as String?;
    if (hours == null) return true;
    if (hours == '24/7') return true;
    return true; // Simplified
  }
}

class FeaturedDishModel extends FeaturedDish {
  const FeaturedDishModel({
    required super.id,
    required super.name,
    required super.originalPrice,
    super.salePrice,
    super.imageUrl,
    required super.category,
    required super.isFlashSale,
    super.flashSaleEnd,
    super.description,
    super.rating,
    super.reviewCount,
  });

  factory FeaturedDishModel.fromMap(Map<String, dynamic> map) =>
      FeaturedDishModel(
        id: map['id'] as String? ?? '',
        name: map['name'] as String? ?? '',
        originalPrice:
        (map['original_price'] as num?)?.toDouble() ?? 0.0,
        salePrice: (map['sale_price'] as num?)?.toDouble(),
        imageUrl: map['imageUrl'] as String?,
        category: map['category'] as String? ?? 'other',
        isFlashSale: map['is_flash_sale'] as bool? ?? false,
        description: map['description'] as String?,
        rating: (map['rating'] as num?)?.toDouble() ?? 0.0,
        reviewCount: (map['review_count'] as num?)?.toInt() ?? 0,
        flashSaleEnd: map['flash_sale_end'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
            (map['flash_sale_end'] as num).toInt())
            : null,
      );

  factory FeaturedDishModel.fromEntity(FeaturedDish e) =>
      FeaturedDishModel(
        id: e.id,
        name: e.name,
        originalPrice: e.originalPrice,
        salePrice: e.salePrice,
        imageUrl: e.imageUrl,
        category: e.category,
        isFlashSale: e.isFlashSale,
        flashSaleEnd: e.flashSaleEnd,
        description: e.description,
        rating: e.rating,
        reviewCount: e.reviewCount,
      );

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'original_price': originalPrice,
    'sale_price': salePrice,
    'imageUrl': imageUrl,
    'category': category,
    'is_flash_sale': isFlashSale,
    'flash_sale_end': flashSaleEnd?.millisecondsSinceEpoch,
    'description': description,
    'rating': rating,
    'review_count': reviewCount,
  };
}