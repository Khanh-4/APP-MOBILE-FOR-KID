import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/settings/security_settings.dart';

void main() {
  test(
    'requires the current PIN to change it and locks after repeated failures',
    () {
      var now = DateTime(2026, 12, 17, 10);
      final security = SecuritySettings(isDemo: true, clock: () => now);
      addTearDown(security.dispose);

      expect(security.verifyPin('2468'), PinResult.notSet);
      expect(security.saveDemoPin('ab'), isFalse);
      expect(security.saveDemoPin('2468'), isTrue);
      expect(security.saveDemoPin('1357', currentPin: '0000'), isFalse);
      for (var i = 0; i < 3; i++) {
        expect(security.verifyPin('0000'), PinResult.incorrect);
      }
      expect(security.verifyPin('0000'), PinResult.locked);
      expect(security.verifyPin('2468'), PinResult.locked);
      now = now.add(const Duration(seconds: 30));
      expect(security.saveDemoPin('1357', currentPin: '2468'), isTrue);
      expect(security.verifyPin('2468'), PinResult.incorrect);
      expect(security.verifyPin('1357'), PinResult.accepted);
    },
  );

  test('never enables the simulated credentials outside the demo session', () {
    final security = SecuritySettings(isDemo: false);
    addTearDown(security.dispose);
    expect(security.saveDemoPin('2468'), isFalse);
    security.setDemoFingerprint(true);
    expect(security.hasPin, isFalse);
    expect(security.fingerprintEnabled, isFalse);
  });
}
