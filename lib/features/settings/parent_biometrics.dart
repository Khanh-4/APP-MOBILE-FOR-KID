import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The unlock preference belongs to one account on this device.
class ParentBiometrics {
  ParentBiometrics(String parentUid) : _key = 'parentBiometrics:$parentUid';

  final String _key;
  final _prefs = SharedPreferencesAsync();
  final _auth = LocalAuthentication();

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> enabled() async => await _prefs.getBool(_key) ?? false;

  Future<bool> authenticate({required bool biometricOnly}) =>
      _auth.authenticate(
        localizedReason: 'Xác thực phụ huynh để mở khóa KidTime',
        biometricOnly: biometricOnly,
      );

  Future<String?> setEnabled(bool enabled) async {
    if (enabled && (await _auth.getAvailableBiometrics()).isEmpty) {
      return 'Hãy đăng ký vân tay trong Cài đặt Android trước.';
    }
    if (!await authenticate(biometricOnly: enabled)) {
      return 'Chưa xác thực được trên thiết bị.';
    }
    await _prefs.setBool(_key, enabled);
    return null;
  }
}
