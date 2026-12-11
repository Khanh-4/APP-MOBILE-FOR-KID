import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/domain/daily_allowance.dart';

void main() {
  group('DailyAllowance', () {
    test('remaining minutes never go below zero', () {
      const allowance = DailyAllowance(limitMinutes: 60, usedMinutes: 75);

      expect(allowance.remainingMinutes, 0);
      expect(allowance.isExhausted, isTrue);
      expect(allowance.remainingFraction, 0);
    });

    test('remaining fraction is the share of today total left', () {
      const allowance = DailyAllowance(limitMinutes: 120, usedMinutes: 90);

      expect(allowance.remainingMinutes, 30);
      expect(allowance.remainingFraction, 0.25);
    });

    test('zero limit yields zero fraction instead of dividing by zero', () {
      const allowance = DailyAllowance(limitMinutes: 0, usedMinutes: 0);

      expect(allowance.remainingFraction, 0);
    });

    test('withBonus returns a new allowance with extra minutes', () {
      const original = DailyAllowance(limitMinutes: 60, usedMinutes: 60);

      final extended = original.withBonus(15);

      expect(extended.totalMinutes, 75);
      expect(extended.remainingMinutes, 15);
      expect(original.bonusMinutes, 0);
    });

    test('withBonus rejects non-positive minutes', () {
      const allowance = DailyAllowance(limitMinutes: 60, usedMinutes: 0);

      expect(() => allowance.withBonus(0), throwsArgumentError);
    });
  });

  group('AppAllowance', () {
    test('has no remaining value when the app has no own limit', () {
      const app = AppAllowance(appName: 'Zalo', usedMinutes: 10);

      expect(app.hasLimit, isFalse);
      expect(app.remainingMinutes, isNull);
      expect(app.isExhausted, isFalse);
    });

    test('is exhausted once usage reaches its limit', () {
      const app = AppAllowance(
        appName: 'YouTube',
        usedMinutes: 50,
        limitMinutes: 45,
      );

      expect(app.remainingMinutes, 0);
      expect(app.isExhausted, isTrue);
    });
  });
}
