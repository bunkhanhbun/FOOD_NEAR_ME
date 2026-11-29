import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/chat_message.dart';
import 'auth_provider.dart';
import 'location_provider.dart';

class ChatState {
  final List<ChatMessage> messages;
  final bool isLoading;

  const ChatState({this.messages = const [], this.isLoading = false});

  ChatState copyWith({List<ChatMessage>? messages, bool? isLoading}) =>
      ChatState(
        messages: messages ?? this.messages,
        isLoading: isLoading ?? this.isLoading,
      );
}

class ChatNotifier extends StateNotifier<ChatState> {
  final Ref _ref;
  ChatNotifier(this._ref) : super(const ChatState());

  Future<void> send(String text) async {
    final message = text.trim();
    if (message.isEmpty || state.isLoading) return;

    final location = _ref.read(locationProvider);

    // Lịch sử gửi lên server = các tin trước đó (bỏ tin báo lỗi)
    final history = state.messages
        .where((m) => !m.isError)
        .map((m) => {
      'role': m.role == ChatRole.user ? 'user' : 'assistant',
      'text': m.text,
    })
        .toList();

    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(role: ChatRole.user, text: message),
      ],
      isLoading: true,
    );

    try {
      final result = await _ref.read(apiDataSourceProvider).chat(
        message: message,
        lat: location.lat ?? 16.0544,
        lng: location.lng ?? 108.2022,
        history: history,
      );
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(
            role: ChatRole.assistant,
            text: result.reply,
            restaurants: result.restaurants,
            dishes: result.dishes,
          ),
        ],
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(
            role: ChatRole.assistant,
            text: _errorText(e),
            isError: true,
          ),
        ],
        isLoading: false,
      );
    }
  }

  void clear() => state = const ChatState();

  String _errorText(Object e) {
    if (e is DioException) {
      final code = e.response?.statusCode;
      if (code == 429) {
        return 'Bạn nhắn hơi nhiều rồi, thử lại sau một lúc nhé.';
      }
      if (code == 502 || code == 503) {
        return 'Trợ lý đang bận, bạn thử lại sau ít phút nhé.';
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.connectionError) {
        return 'Không kết nối được máy chủ. Hãy kiểm tra mạng và server.';
      }
    }
    return 'Có lỗi xảy ra, bạn thử lại nhé.';
  }
}

final chatProvider = StateNotifierProvider<ChatNotifier, ChatState>(
      (ref) => ChatNotifier(ref),
);