import 'package:flutter/foundation.dart';

enum PinResult { accepted, incorrect, locked, notSet }

/// Session-only state for the FR-17 demo. Never pass a real PIN to this model.
class SecuritySettings extends ChangeNotifier {
  SecuritySettings({required this.isDemo, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final bool isDemo;
  final DateTime Function() _clock;
  String? _demoPin;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  bool _fingerprintEnabled = false;

  bool get hasPin => _demoPin != null;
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

  PinResult verifyPin(String pin) {
    if (!hasPin) return PinResult.notSet;
    final now = _clock();
    if (_lockedUntil case final until?) {
      if (now.isBefore(until)) return PinResult.locked;
      _lockedUntil = null;
      _failedAttempts = 0;
    }
    if (pin == _demoPin) {
      _failedAttempts = 0;
      return PinResult.accepted;
    }
    _failedAttempts++;
    if (_failedAttempts >= 5) {
      _lockedUntil = now.add(const Duration(seconds: 30));
      return PinResult.locked;
    }
    return PinResult.incorrect;
  }

  void setDemoFingerprint(bool enabled) {
    if (!isDemo || _fingerprintEnabled == enabled) return;
    _fingerprintEnabled = enabled;
    notifyListeners();
  }
}
