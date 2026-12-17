import 'dart:async';

import '../models/app_user.dart';
import 'auth_repository.dart';

/// Bản giả lưu tài khoản trong bộ nhớ, dùng trong test.
///
/// Mô phỏng các lỗi thường gặp của Firebase: email sai định dạng, mật khẩu
/// dưới 6 ký tự, email đã có người dùng, sai email hoặc mật khẩu.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AppUser? signedIn}) : _current = signedIn {
    if (signedIn != null) {
      _accounts[signedIn.email] = (password: '', user: signedIn);
    }
  }

  final _accounts = <String, ({String password, AppUser user})>{};
  final _changes = StreamController<AppUser?>.broadcast();
  AppUser? _current;
  int _nextId = 1;

  /// Các email đã được "gửi" thư đặt lại mật khẩu, để test kiểm tra.
  final sentPasswordResets = <String>[];

  /// Gán lỗi này thì lần gọi tiếp theo sẽ ném nó (ví dụ giả lập mất mạng).
  AuthErrorCode? nextError;

  AppUser? get currentUser => _current;

  @override
  Stream<AppUser?> authStateChanges() {
    // Nghe _changes ngay lúc có người subscribe (không chờ như async*), để
    // không lỡ thay đổi xảy ra liền sau đó, giống Firebase.
    StreamSubscription<AppUser?>? forward;
    late final StreamController<AppUser?> controller;
    controller = StreamController<AppUser?>(
      onListen: () {
        controller.add(_current);
        forward = _changes.stream.listen(controller.add);
      },
      // Không trả Future của cancel(): Stream.first sẽ chờ nó và làm treo
      // testWidgets (Future đó hoàn tất ngoài vùng thời gian giả).
      onCancel: () {
        forward?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    _throwIfQueued();
    if (!_looksLikeEmail(email)) {
      throw const AuthFailure(AuthErrorCode.invalidEmail);
    }
    final account = _accounts[_normalize(email)];
    if (account == null || account.password != password) {
      throw const AuthFailure(AuthErrorCode.wrongCredentials);
    }
    _emit(account.user);
  }

  @override
  Future<void> register({
    required String displayName,
    required String email,
    required String password,
  }) async {
    _throwIfQueued();
    final key = _normalize(email);
    if (!_looksLikeEmail(email)) {
      throw const AuthFailure(AuthErrorCode.invalidEmail);
    }
    if (password.length < 6) {
      throw const AuthFailure(AuthErrorCode.weakPassword);
    }
    if (_accounts.containsKey(key)) {
      throw const AuthFailure(AuthErrorCode.emailInUse);
    }

    final user = AppUser(
      uid: 'fake-uid-${_nextId++}',
      email: key,
      displayName: displayName.trim(),
    );
    _accounts[key] = (password: password, user: user);
    _emit(user);
  }

  /// Tài khoản Google mà lần [signInWithGoogle] tiếp theo sẽ trả về.
  AppUser googleAccount = const AppUser(
    uid: 'fake-google-uid',
    email: 'me@gmail.com',
    displayName: 'Phụ huynh Google',
  );

  @override
  Future<void> signInWithGoogle() async {
    _throwIfQueued();
    _accounts.putIfAbsent(
      googleAccount.email,
      () => (password: '', user: googleAccount),
    );
    _emit(_accounts[googleAccount.email]!.user);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    _throwIfQueued();
    if (!_looksLikeEmail(email)) {
      throw const AuthFailure(AuthErrorCode.invalidEmail);
    }
    // Giống Firebase khi bật bảo vệ email: không báo email có tồn tại hay không.
    sentPasswordResets.add(_normalize(email));
  }

  @override
  Future<void> signOut() async => _emit(null);

  @override
  Future<String> signInAsDevice() async {
    _throwIfQueued();
    final current = _current;
    if (current != null && current.isAnonymous) return current.uid;
    final device = AppUser(
      uid: 'fake-device-${_nextId++}',
      email: '',
      isAnonymous: true,
    );
    _emit(device);
    return device.uid;
  }

  Future<void> dispose() => _changes.close();

  void _emit(AppUser? user) {
    _current = user;
    _changes.add(user);
  }

  void _throwIfQueued() {
    final error = nextError;
    if (error != null) {
      nextError = null;
      throw AuthFailure(error);
    }
  }

  static String _normalize(String email) => email.trim().toLowerCase();

  static bool _looksLikeEmail(String email) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim());
}
