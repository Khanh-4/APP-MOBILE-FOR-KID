import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firestore_pin_store.dart';
import 'parent_biometrics.dart';
import 'pin_verifier.dart';

enum PinResult { accepted, incorrect, locked, notSet, unavailable }

class SecuritySettings extends ChangeNotifier {
  SecuritySettings({
    required this.isDemo,
    DateTime Function()? clock,
    FirestorePinStore? pinStore,
    String? parentUid,
    String? childId,
  }) : _clock = clock ?? DateTime.now,
       _store = pinStore,
       _parentUid = parentUid,
       _childId = childId,
       _biometrics = parentUid != null && ParentBiometrics.supported
           ? ParentBiometrics(parentUid)
           : null {
    final stream = parentUid != null
        ? pinStore?.watchParentPin(parentUid)
        : childId != null
        ? pinStore?.watchChildPin(childId)
        : null;
    if (stream != null) {
      pinLoading = true;
      _pinSubscription = stream.listen(
        (verifier) {
          if (_verifier != verifier) pinRevision++;
          _verifier = verifier;
          pinLoading = false;
          pinError = null;
          unawaited(_syncChildPins());
          _notify();
        },
        onError: (Object error) {
          pinLoading = false;
          pinError = 'Không tải được PIN. Kiểm tra kết nối rồi mở lại.';
          _notify();
        },
      );
    }
    if (_biometrics != null) unawaited(loadBiometrics());
  }

  final bool isDemo;
  final DateTime Function() _clock;
  final FirestorePinStore? _store;
  final String? _parentUid;
  final String? _childId;
  final ParentBiometrics? _biometrics;
  late final _prefs = SharedPreferencesAsync();
  StreamSubscription<String?>? _pinSubscription;
  Set<String> _children = {};
  final _syncedChildren = <String>{};
  String? _demoPin;
  String? _verifier;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  bool _fingerprintEnabled = false;
  bool _disposed = false;

  bool pinLoading = false;
  String? pinError;
  int pinRevision = 0;
  bool _savingPin = false;
  bool _checkingPin = false;
  bool _syncingPins = false;
  bool _loadingBiometrics = false;
  bool _biometricsLoaded = false;
  String? biometricError;

  bool get hasPin => _demoPin != null || _verifier != null;
  bool get canEditPin => isDemo || (_parentUid != null && _store != null);
  bool get canUseBiometrics => isDemo || _biometrics != null;
  bool get biometricsReady => _biometrics == null || _biometricsLoaded;
  bool get fingerprintEnabled => _fingerprintEnabled;

  static bool validPin(String value) => RegExp(r'^\d{4,6}$').hasMatch(value);

  bool saveDemoPin(String pin, {String? currentPin}) {
    if (!isDemo || !validPin(pin)) return false;
    if (hasPin && verifyPin(currentPin ?? '') != PinResult.accepted) {
      return false;
    }
    _demoPin = pin;
    _failedAttempts = 0;
    _lockedUntil = null;
    notifyListeners();
    return true;
  }

  Future<String?> savePin(String pin, {String? currentPin}) async {
    if (!validPin(pin)) return 'Nhập từ 4 đến 6 chữ số.';
    if (isDemo) {
      return saveDemoPin(pin, currentPin: currentPin)
          ? null
          : 'PIN hiện tại chưa đúng hoặc đang tạm khóa.';
    }
    final store = _store;
    final uid = _parentUid;
    if (store == null || uid == null || pinLoading || pinError != null) {
      return 'Chưa tải được cài đặt PIN.';
    }
    if (_savingPin) return 'Đang lưu PIN.';
    _savingPin = true;
    final previous = _verifier;
    try {
      if (previous != null) {
        if (_isLocked()) return 'Thử lại sau 30 giây.';
        final matches = await PinVerifier.matches(currentPin ?? '', previous);
        if (_recordResult(matches) != PinResult.accepted) {
          return 'PIN hiện tại chưa đúng hoặc đang tạm khóa.';
        }
      }
      final verifier = await PinVerifier.create(pin);
      final children = _children;
      await store.save(
        uid: uid,
        children: children,
        previous: previous,
        verifier: verifier,
      );
      _syncedChildren.addAll(children);
      if (_verifier != verifier) pinRevision++;
      _verifier = verifier;
      _notify();
      return null;
    } on FormatException {
      return 'Định dạng PIN cũ không được hỗ trợ.';
    } catch (_) {
      return 'Không lưu được PIN. Kiểm tra kết nối rồi thử lại.';
    } finally {
      _savingPin = false;
      unawaited(_syncChildPins());
    }
  }

  void setChildren(Iterable<String> childIds) {
    _children = childIds.toSet();
    _syncedChildren.retainAll(_children);
    unawaited(_syncChildPins());
  }

  Future<void> _syncChildPins() async {
    final store = _store;
    final uid = _parentUid;
    if (_disposed ||
        _savingPin ||
        _syncingPins ||
        store == null ||
        uid == null ||
        _verifier == null) {
      return;
    }
    final missing = _children.difference(_syncedChildren);
    if (missing.isEmpty) return;
    _syncingPins = true;
    var synced = false;
    try {
      await store.syncChildren(uid, missing);
      _syncedChildren.addAll(missing.intersection(_children));
      synced = true;
    } catch (_) {
      debugPrint('Chưa thể đồng bộ PIN cho các hồ sơ mới.');
    } finally {
      _syncingPins = false;
    }
    if (synced) unawaited(_syncChildPins());
  }

  PinResult verifyPin(String pin) {
    if (_demoPin == null) return PinResult.notSet;
    if (_isLocked()) return PinResult.locked;
    return _recordResult(pin == _demoPin);
  }

  Future<PinResult> checkChildPin(String pin) async {
    if (isDemo) return verifyPin(pin);
    final id = _childId;
    final store = _store;
    if (id == null || store == null || _checkingPin) {
      return PinResult.unavailable;
    }
    _checkingPin = true;
    final attemptsKey = 'pinAttempts:$id';
    final lockedKey = 'pinLockedUntil:$id';
    try {
      _failedAttempts = await _prefs.getInt(attemptsKey) ?? 0;
      final until = await _prefs.getInt(lockedKey);
      _lockedUntil = until == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(until);
      if (_isLocked()) return PinResult.locked;
      final verifier = await store.readChildPin(id);
      if (verifier == null) return PinResult.notSet;
      final result = _recordResult(await PinVerifier.matches(pin, verifier));
      await _prefs.setInt(attemptsKey, _failedAttempts);
      if (_lockedUntil case final lock?) {
        await _prefs.setInt(lockedKey, lock.millisecondsSinceEpoch);
      } else {
        await _prefs.remove(lockedKey);
      }
      return result;
    } catch (_) {
      return PinResult.unavailable;
    } finally {
      _checkingPin = false;
    }
  }

  bool _isLocked() {
    final now = _clock();
    if (_lockedUntil case final until?) {
      if (now.isBefore(until)) return true;
      _lockedUntil = null;
      _failedAttempts = 0;
    }
    return false;
  }

  PinResult _recordResult(bool matches) {
    if (matches) {
      _failedAttempts = 0;
      return PinResult.accepted;
    }
    _failedAttempts++;
    if (_failedAttempts >= 5) {
      _lockedUntil = _clock().add(const Duration(seconds: 30));
      return PinResult.locked;
    }
    return PinResult.incorrect;
  }

  void setDemoFingerprint(bool enabled) {
    if (!isDemo || _fingerprintEnabled == enabled) return;
    _fingerprintEnabled = enabled;
    notifyListeners();
  }

  Future<void> loadBiometrics() async {
    final biometrics = _biometrics;
    if (biometrics == null || _loadingBiometrics) return;
    _loadingBiometrics = true;
    biometricError = null;
    try {
      _fingerprintEnabled = await biometrics.enabled();
      _biometricsLoaded = true;
    } catch (_) {
      biometricError = 'Không đọc được cài đặt mở khóa.';
    } finally {
      _loadingBiometrics = false;
      _notify();
    }
  }

  Future<String?> changeFingerprint(bool enabled) async {
    if (isDemo) {
      setDemoFingerprint(enabled);
      return null;
    }
    final biometrics = _biometrics;
    if (biometrics == null) {
      return 'Thiết bị này chưa hỗ trợ mở khóa sinh trắc học.';
    }
    try {
      final error = await biometrics.setEnabled(enabled);
      if (error == null) {
        _fingerprintEnabled = enabled;
        _notify();
      }
      return error;
    } catch (_) {
      return 'Không xác thực được. Kiểm tra khóa màn hình và vân tay đã đăng ký.';
    }
  }

  Future<bool> authenticateParent({required bool biometricOnly}) async {
    try {
      return await _biometrics?.authenticate(biometricOnly: biometricOnly) ??
          false;
    } catch (_) {
      return false;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_pinSubscription?.cancel());
    super.dispose();
  }
}
