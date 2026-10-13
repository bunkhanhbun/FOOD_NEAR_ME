abstract class Failure {
  final String message;
  const Failure(this.message);
}

class ServerFailure extends Failure {
  const ServerFailure([super.message = 'Lỗi máy chủ']);
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Không có kết nối mạng']);
}

class LocationFailure extends Failure {
  const LocationFailure([super.message = 'Không thể lấy vị trí']);
}

class PermissionFailure extends Failure {
  const PermissionFailure([super.message = 'Không có quyền truy cập']);
}

class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Lỗi xác thực']);
}

class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'Không tìm thấy dữ liệu']);
}