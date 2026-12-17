import '../models/app_user.dart';

/// Hợp đồng đăng nhập của phụ huynh (FR-01, người phụ trách: Hợp).
///
/// Provider và màn hình chỉ phụ thuộc interface này: chạy thật dùng
/// [FirebaseAuthRepository], test dùng [FakeAuthRepository].
abstract interface class AuthRepository {
  /// Phát người dùng hiện tại ngay khi nghe, rồi phát lại mỗi lần đăng nhập,
  /// đăng xuất hoặc đổi thông tin. `null` nghĩa là chưa đăng nhập.
  Stream<AppUser?> authStateChanges();

  /// Ném [AuthFailure] nếu sai email/mật khẩu, mất mạng...
  Future<void> signIn({required String email, required String password});

  /// Tạo tài khoản rồi đăng nhập luôn. Ném [AuthFailure] khi thất bại.
  Future<void> register({
    required String displayName,
    required String email,
    required String password,
  });

  /// Đăng nhập bằng tài khoản Google; lần đầu thì tạo tài khoản luôn.
  /// Ném [AuthFailure] với [AuthErrorCode.cancelled] nếu người dùng đóng hộp
  /// chọn tài khoản.
  Future<void> signInWithGoogle();

  /// Gửi email đặt lại mật khẩu. Ném [AuthFailure] khi thất bại.
  Future<void> sendPasswordReset(String email);

  Future<void> signOut();

  /// Máy con (FR-03): đăng nhập ẩn danh, hoặc dùng lại phiên ẩn danh đang
  /// có, rồi trả về uid dùng làm `deviceUid`.
  Future<String> signInAsDevice();
}

/// Các loại lỗi đăng nhập mà giao diện cần phân biệt để báo cho người dùng.
enum AuthErrorCode {
  invalidEmail,
  wrongCredentials,
  emailInUse,
  weakPassword,
  userDisabled,
  tooManyRequests,
  network,

  /// Cách đăng nhập này chưa được bật trong Firebase Console.
  notEnabled,

  /// Đăng nhập Google chưa cấu hình đủ (SHA-1, google-services.json...).
  googleNotConfigured,

  /// Email này đã đăng ký bằng cách khác (ví dụ mật khẩu).
  accountExistsWithOtherMethod,

  /// Người dùng tự hủy (đóng hộp chọn tài khoản Google): không phải lỗi.
  cancelled,
  unknown,
}

/// Lỗi do repository ném ra, đã quy về [AuthErrorCode].
class AuthFailure implements Exception {
  const AuthFailure(this.code);

  final AuthErrorCode code;

  @override
  String toString() => 'AuthFailure(${code.name})';
}
