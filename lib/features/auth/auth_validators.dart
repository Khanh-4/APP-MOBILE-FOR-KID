/// Kiểm tra dữ liệu nhập trên form đăng nhập/đăng ký trước khi gọi Firebase.
///
/// Trả về câu báo lỗi, hoặc `null` khi hợp lệ (đúng kiểu `validator` của
/// `TextFormField`).
abstract final class AuthValidators {
  static final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Firebase yêu cầu tối thiểu 6 ký tự.
  static const minPasswordLength = 6;

  static String? displayName(String? value) {
    if (value == null || value.trim().isEmpty) return 'Nhập tên của bạn';
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Nhập email';
    if (!_emailPattern.hasMatch(email)) return 'Email không đúng định dạng';
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) return 'Nhập mật khẩu';
    if (value.length < minPasswordLength) {
      return 'Mật khẩu cần ít nhất $minPasswordLength ký tự';
    }
    return null;
  }

  static String? confirmPassword(String? value, String password) {
    if (value != password) return 'Mật khẩu nhập lại không khớp';
    return null;
  }
}
