import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/repositories/auth_repository.dart';
import 'package:kidtime/data/repositories/firebase_auth_repository.dart';

void main() {
  test('maps Firebase error codes to AuthErrorCode', () {
    expect(authErrorFromFirebase('invalid-email'), AuthErrorCode.invalidEmail);
    expect(
      authErrorFromFirebase('email-already-in-use'),
      AuthErrorCode.emailInUse,
    );
    expect(authErrorFromFirebase('weak-password'), AuthErrorCode.weakPassword);
    expect(authErrorFromFirebase('user-disabled'), AuthErrorCode.userDisabled);
    expect(
      authErrorFromFirebase('too-many-requests'),
      AuthErrorCode.tooManyRequests,
    );
    expect(
      authErrorFromFirebase('network-request-failed'),
      AuthErrorCode.network,
    );
    expect(
      authErrorFromFirebase('operation-not-allowed'),
      AuthErrorCode.notEnabled,
    );
    expect(authErrorFromFirebase('something-new'), AuthErrorCode.unknown);
  });

  test('treats every wrong email or password code the same way', () {
    for (final code in [
      'user-not-found',
      'wrong-password',
      'invalid-credential',
      'INVALID_LOGIN_CREDENTIALS',
    ]) {
      expect(
        authErrorFromFirebase(code),
        AuthErrorCode.wrongCredentials,
        reason: code,
      );
    }
  });
}
