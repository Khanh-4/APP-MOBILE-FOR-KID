import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../models/app_user.dart';
import 'auth_repository.dart';

/// [AuthRepository] chạy thật trên Firebase Authentication: email/mật khẩu
/// hoặc Google cho phụ huynh, ẩn danh cho máy con.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    GoogleSignIn? googleSignIn,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = firestore ?? FirebaseFirestore.instance,
       _googleOverride = googleSignIn;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final GoogleSignIn? _googleOverride;
  Future<void>? _googleInit;

  // Lấy lúc cần, để test không đăng nhập Google không chạm tới plugin.
  GoogleSignIn get _google => _googleOverride ?? GoogleSignIn.instance;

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
              isAnonymous: user.isAnonymous,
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
      final user = credential.user!;
      await user.updateDisplayName(displayName.trim());
      await _saveProfile(user.uid, displayName.trim(), email.trim());
    });
  }

  @override
  Future<void> signInWithGoogle() async {
    try {
      // initialize chỉ được gọi một lần. Trên Android, client ID lấy từ
      // google-services.json (cần bật Google trong Firebase Console).
      await (_googleInit ??= _google.initialize());
      final account = await _google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw const AuthFailure(AuthErrorCode.googleNotConfigured);
      }
      await _guard(() async {
        final credential = await _auth.signInWithCredential(
          GoogleAuthProvider.credential(idToken: idToken),
        );
        if (credential.additionalUserInfo?.isNewUser ?? false) {
          await _saveProfile(
            credential.user!.uid,
            account.displayName ?? '',
            account.email,
          );
        }
      });
    } on GoogleSignInException catch (e) {
      debugPrint('Google Sign-In lỗi: ${e.code} ${e.description}');
      throw AuthFailure(googleErrorCode(e.code));
    }
  }

  /// Hồ sơ phụ huynh users/{uid} (docs/04-data-model.md). Tài khoản đã tạo
  /// xong; lỗi ghi hồ sơ không được làm hỏng việc đăng ký.
  Future<void> _saveProfile(
    String uid,
    String displayName,
    String email,
  ) async {
    try {
      await _db.collection('users').doc(uid).set({
        'displayName': displayName,
        'email': email,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Không ghi được users/$uid: $e');
    }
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
  Future<void> signOut() async {
    // Đăng xuất cả Google để lần sau được chọn lại tài khoản.
    if (_googleInit != null) {
      try {
        await _google.signOut();
      } catch (e) {
        debugPrint('Google signOut lỗi: $e');
      }
    }
    await _auth.signOut();
  }

  @override
  Future<String> signInAsDevice() async {
    final current = _auth.currentUser;
    if (current != null && current.isAnonymous) return current.uid;
    late final UserCredential credential;
    await _guard(() async => credential = await _auth.signInAnonymously());
    return credential.user!.uid;
  }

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
  'operation-not-allowed' ||
  'admin-restricted-operation' => AuthErrorCode.notEnabled,
  'account-exists-with-different-credential' =>
    AuthErrorCode.accountExistsWithOtherMethod,
  _ => AuthErrorCode.unknown,
};

/// Quy lỗi của Google Sign-In về [AuthErrorCode].
AuthErrorCode googleErrorCode(GoogleSignInExceptionCode code) => switch (code) {
  GoogleSignInExceptionCode.canceled ||
  GoogleSignInExceptionCode.interrupted => AuthErrorCode.cancelled,
  GoogleSignInExceptionCode.clientConfigurationError ||
  GoogleSignInExceptionCode.providerConfigurationError =>
    AuthErrorCode.googleNotConfigured,
  _ => AuthErrorCode.unknown,
};
