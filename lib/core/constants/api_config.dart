class ApiConfig {
  ApiConfig._();

  // Android emulator gọi máy tính qua 10.0.2.2.
  // Điện thoại thật: dùng IP mạng LAN của máy tính, ví dụ http://192.168.1.10:8000
  static const baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.1.200:8000',
  );
}