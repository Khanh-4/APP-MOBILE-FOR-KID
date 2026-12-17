import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/app_user.dart';
import '../../data/repositories/auth_repository.dart';

/// Trạng thái đăng nhập của phụ huynh (FR-01, người phụ trách: Hợp).
///
/// Nghe [AuthRepository.authStateChanges] để biết đã đăng nhập hay chưa;
/// các lệnh đăng nhập, đăng ký... trả về `true` khi thành công, còn lỗi thì
/// đặt [errorMessage] bằng tiếng Việt để màn hình hiển thị.
class AuthStateProvider extends ChangeNotifier {
  AuthStateProvider({required this._repository}) {
    _subscription = _repository.authStateChanges().listen(
      _onUser,
      onError: _onStreamError,
    );
  }

  final AuthRepository _repository;
  late final StreamSubscription<AppUser?> _subscription;

  AppUser? _user;
  bool _isInitializing = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  /// `null` khi chưa đăng nhập.
  AppUser? get user => _user;

  /// `true` cho tới khi biết phiên đăng nhập cũ còn hay không, để không
  /// nháy màn đăng nhập với người đã đăng nhập từ trước.
  bool get isInitializing => _isInitializing;

  /// `true` trong lúc chờ Firebase trả lời, để khóa nút và hiện vòng xoay.
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  Future<bool> signIn({required String email, required String password}) =>
      _run(() => _repository.signIn(email: email, password: password));

  Future<bool> register({
    required String displayName,
    required String email,
    required String password,
  }) => _run(
    () => _repository.register(
      displayName: displayName,
      email: email,
      password: password,
    ),
  );

  /// Đăng nhập Google. Người dùng tự đóng hộp chọn tài khoản thì trả về
  /// `false` mà không báo lỗi.
  Future<bool> signInWithGoogle() => _run(() => _repository.signInWithGoogle());

  Future<bool> sendPasswordReset(String email) =>
      _run(() => _repository.sendPasswordReset(email));

  Future<void> signOut() async {
    try {
      await _repository.signOut();
    } catch (e) {
      debugPrint('signOut thất bại: $e');
    }
  }

  /// Xóa thông báo lỗi, ví dụ khi chuyển giữa đăng nhập và đăng ký.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on AuthFailure catch (e) {
      _errorMessage = e.code == AuthErrorCode.cancelled
          ? null
          : messageFor(e.code);
      return false;
    } catch (e) {
      debugPrint('Lỗi đăng nhập không mong đợi: $e');
      _errorMessage = messageFor(AuthErrorCode.unknown);
      return false;
    } finally {
      _isSubmitting = false;
      // Provider có thể đã bị dispose nếu màn hình đóng trong lúc chờ.
      if (!_disposed) notifyListeners();
    }
  }

  /// Câu báo lỗi hiển thị cho người dùng.
  static String messageFor(AuthErrorCode code) => switch (code) {
    AuthErrorCode.invalidEmail => 'Email không đúng định dạng.',
    AuthErrorCode.wrongCredentials => 'Email hoặc mật khẩu không đúng.',
    AuthErrorCode.emailInUse => 'Email này đã có tài khoản. Hãy đăng nhập.',
    AuthErrorCode.weakPassword => 'Mật khẩu cần ít nhất 6 ký tự.',
    AuthErrorCode.userDisabled => 'Tài khoản này đã bị khóa.',
    AuthErrorCode.tooManyRequests =>
      'Bạn thử quá nhiều lần. Đợi vài phút rồi thử lại.',
    AuthErrorCode.network =>
      'Không có kết nối mạng. Kiểm tra mạng rồi thử lại.',
    AuthErrorCode.notEnabled =>
      'Cách đăng nhập này chưa được bật trên Firebase.',
    AuthErrorCode.googleNotConfigured =>
      'Đăng nhập Google chưa được cấu hình cho máy này (xem README).',
    AuthErrorCode.accountExistsWithOtherMethod =>
      'Email này đã đăng ký bằng mật khẩu. Hãy đăng nhập bằng email.',
    AuthErrorCode.cancelled => 'Đã hủy đăng nhập.',
    AuthErrorCode.unknown => 'Có lỗi xảy ra. Thử lại sau.',
  };

  void _onUser(AppUser? user) {
    _user = user;
    _isInitializing = false;
    notifyListeners();
  }

  void _onStreamError(Object error) {
    debugPrint('authStateChanges lỗi: $error');
    _user = null;
    _isInitializing = false;
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
