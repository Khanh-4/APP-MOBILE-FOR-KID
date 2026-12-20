import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/domain/rule_engine.dart';
import 'package:kidtime/features/child/child_today.dart';
import 'package:kidtime/native/native_bridge.dart';

void main() {
  // Thứ Bảy 19/12/2026, 15:00.
  final saturday = DateTime(2026, 12, 19, 15);
  const yt = 'com.google.android.youtube';
  const usage = UsageToday(totalMinutes: 85, appMinutes: {yt: 42});

  ChildToday build(Map<String, Object?> rules, {UsageToday u = usage}) =>
      ChildToday.fromRules(
        childName: 'Bin',
        rules: Rules.fromMap(rules),
        usage: u,
        appNames: const {yt: 'YouTube'},
        now: saturday,
      );

  test('uses today\'s daily limit and the used minutes', () {
    final today = build({
      'dailyLimitMin': {'sat': 120, 'mon': 60},
    });
    expect(today.childName, 'Bin');
    expect(today.hasDailyLimit, isTrue);
    expect(today.allowance.totalMinutes, 120);
    expect(today.allowance.remainingMinutes, 35);
  });

  test('no limit for today means hasDailyLimit is false', () {
    final today = build({
      'dailyLimitMin': {'mon': 60},
    });
    expect(today.hasDailyLimit, isFalse);
    expect(today.allowance.usedMinutes, 85);
  });

  test('bonus counts only on its own day', () {
    final todayBonus = build({
      'dailyLimitMin': {'sat': 120},
      'bonus': {'date': '2026-12-19', 'minutes': 15},
    });
    expect(todayBonus.allowance.totalMinutes, 135);

    final oldBonus = build({
      'dailyLimitMin': {'sat': 120},
      'bonus': {'date': '2026-12-18', 'minutes': 15},
    });
    expect(oldBonus.allowance.totalMinutes, 120);
  });

  test('app limits show readable names and include the bonus', () {
    final today = build({
      'appLimits': {yt: 45, 'org.unknown.game': 30},
      'bonus': {'date': '2026-12-19', 'minutes': 10},
    });
    final apps = {for (final a in today.allowance.apps) a.appName: a};
    expect(apps['YouTube']!.limitMinutes, 55);
    expect(apps['YouTube']!.remainingMinutes, 13);
    // Không có tên dễ đọc: hiện package name; thêm giờ cộng vào mọi app.
    expect(apps['org.unknown.game']!.remainingMinutes, 40);
  });

  test('agrees with RuleEngine on minutes left', () {
    final rules = {
      'dailyLimitMin': {'sat': 60},
      'appLimits': {yt: 45},
      'bonus': {'date': '2026-12-19', 'minutes': 5},
    };
    final today = build(rules);
    final decision = RuleEngine.decide(
      rules: Rules.fromMap(rules),
      now: saturday,
      totalMin: usage.totalMinutes,
      appMin: usage.appMinutes,
      foreground: 'org.other.app',
    );
    // App không giới hạn riêng: RuleEngine chỉ còn giới hạn ngày.
    expect(today.allowance.remainingMinutes, decision.minutesLeft ?? 0);
  });

  test('carries the pause flag', () {
    expect(build({'paused': true}).paused, isTrue);
    expect(build({}).paused, isFalse);
  });
}
