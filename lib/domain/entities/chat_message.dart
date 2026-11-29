import 'restaurant.dart';

enum ChatRole { user, assistant }

class ChatDish {
  final String restaurantId;
  final String restaurantName;
  final String name;
  final double price; // giá đang áp dụng
  final double? originalPrice; // chỉ có khi đang giảm giá
  final bool isFlashSale;
  final String? imageUrl;
  final double? distanceKm;

  const ChatDish({
    required this.restaurantId,
    required this.restaurantName,
    required this.name,
    required this.price,
    this.originalPrice,
    this.isFlashSale = false,
    this.imageUrl,
    this.distanceKm,
  });
}

class ChatMessage {
  final ChatRole role;
  final String text;
  final List<Restaurant> restaurants;
  final List<ChatDish> dishes;
  final bool isError;

  const ChatMessage({
    required this.role,
    required this.text,
    this.restaurants = const [],
    this.dishes = const [],
    this.isError = false,
  });
}