import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_user.dart';
import 'auth_repository.dart';

/// [AuthRepository] chạy thật trên Firebase Authentication (email/mật khẩu).
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth})
    : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Stream<AppUser?> authStateChanges() {
    // userChanges (không phải authStateChanges) để nhận cả lần cập nhật
    // displayName ngay sau khi đăng ký.
    return _auth.userChanges().map(
      (user) => user == null
          ? null
          : AppUser(
              uid: user.uid,
              email: user.email ?? '',
              displayName: user.displayName,
            ),
    );
  }

  @override
  Future<void> signIn({required String email, required String password}) {
    return _guard(
      () => _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      ),
    );
  }

  @override
  Future<void> register({
    required String displayName,
    required String email,
    required String password,
  }) {
    return _guard(() async {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await credential.user?.updateDisplayName(displayName.trim());
    });
  }

  @override
  Future<void> sendPasswordReset(String email) {
    return _guard(() async {
      // Email đặt lại mật khẩu do Firebase gửi sẽ viết bằng tiếng Việt.
      await _auth.setLanguageCode('vi');
      await _auth.sendPasswordResetEmail(email: email.trim());
    });
  }

  @override
  Future<void> signOut() => _auth.signOut();

  /// Đổi [FirebaseAuthException] thành [AuthFailure] để tầng trên không phải
  /// biết mã lỗi của Firebase.
  Future<void> _guard(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(authErrorFromFirebase(e.code));
    }
  }
}

/// Quy mã lỗi của Firebase Auth về [AuthErrorCode].
///
/// Từ khi bật "email enumeration protection", Firebase gộp sai email và sai
/// mật khẩu thành `invalid-credential`; các mã cũ vẫn giữ để chắc chắn.
AuthErrorCode authErrorFromFirebase(String code) => switch (code) {
  'invalid-email' => AuthErrorCode.invalidEmail,
  'user-not-found' ||
  'wrong-password' ||
  'invalid-credential' ||
  'INVALID_LOGIN_CREDENTIALS' => AuthErrorCode.wrongCredentials,
  'email-already-in-use' => AuthErrorCode.emailInUse,
  'weak-password' => AuthErrorCode.weakPassword,
  'user-disabled' => AuthErrorCode.userDisabled,
  'too-many-requests' => AuthErrorCode.tooManyRequests,
  'network-request-failed' => AuthErrorCode.network,
  'operation-not-allowed' => AuthErrorCode.notEnabled,
  _ => AuthErrorCode.unknown,
};
