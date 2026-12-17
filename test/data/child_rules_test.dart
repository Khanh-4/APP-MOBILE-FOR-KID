import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_rules.dart';
import 'package:kidtime/domain/rule_engine.dart';

void main() {
  const rules = ChildRules(
    dailyLimitMin: {DateTime.monday: 120, DateTime.sunday: 180},
    appLimits: {'com.google.android.youtube': 30},
    blockedApps: {'com.roblox.client'},
    schedules: [
      RuleSchedule(
        name: 'Giờ ngủ',
        days: {1, 2, 3},
        start: '21:30',
        end: '06:30',
      ),
    ],
    appNames: {'com.google.android.youtube': 'YouTube'},
  );

  test('toMap uses the Firestore field names from the data model', () {
    final map = rules.toMap();

    expect(map['dailyLimitMin'], {'mon': 120, 'sun': 180});
    expect(map['appLimits'], {'com.google.android.youtube': 30});
    expect(map['blockedApps'], ['com.roblox.client']);
    expect(map['schedules'], [
      {
        'name': 'Giờ ngủ',
        'days': [1, 2, 3],
        'start': '21:30',
        'end': '06:30',
      },
    ]);
  });

  test('fromMap reads back what toMap wrote', () {
    expect(ChildRules.fromMap(rules.toMap()), rules);
  });

  test('the child device rule engine understands the saved rules', () {
    // Đúng dạng Map mà máy con nhận qua NativeBridge.updateRules.
    final engine = Rules.fromMap(rules.toMap());

    expect(engine.dailyLimitMin, {DateTime.monday: 120, DateTime.sunday: 180});
    expect(engine.appLimits, {'com.google.android.youtube': 30});
    expect(engine.blockedApps, {'com.roblox.client'});
    expect(engine.schedules.single.days, {1, 2, 3});
    expect(engine.schedules.single.startMinute, 21 * 60 + 30);
    expect(engine.schedules.single.endMinute, 6 * 60 + 30);

    // Thứ Hai 22:00 nằm trong giờ ngủ → khoá.
    final decision = RuleEngine.decide(
      rules: engine,
      now: DateTime(2026, 12, 14, 22),
      totalMin: 0,
      appMin: const {},
      foreground: 'com.android.chrome',
    );
    expect(decision.lock, LockReason.schedule);
  });

  test('fromMap skips fields with the wrong type', () {
    final parsed = ChildRules.fromMap({
      'dailyLimitMin': {'mon': 'lots', 'tue': 60, 'xyz': 10},
      'appLimits': {'a.b': 15, 'c.d': null},
      'blockedApps': ['x.y', 3],
      'schedules': [
        {
          'name': 'ok',
          'days': [1],
          'start': '08:00',
          'end': '11:00',
        },
        {
          'name': 'bad time',
          'days': [1],
          'start': '8h',
          'end': '11:00',
        },
        'not a map',
      ],
    });

    expect(parsed.dailyLimitMin, {DateTime.tuesday: 60});
    expect(parsed.appLimits, {'a.b': 15});
    expect(parsed.blockedApps, {'x.y'});
    expect(parsed.schedules.map((s) => s.name), ['ok']);
  });

  test('missing document means no rules', () {
    expect(ChildRules.fromMap(null), ChildRules.empty);
  });

  test('overnight schedules are detected', () {
    expect(rules.schedules.single.isOvernight, isTrue);
    expect(
      const RuleSchedule(
        name: '',
        days: {1},
        start: '08:00',
        end: '11:00',
      ).isOvernight,
      isFalse,
    );
  });

  test('appName falls back to the package name', () {
    expect(rules.appName('com.google.android.youtube'), 'YouTube');
    expect(rules.appName('com.roblox.client'), 'com.roblox.client');
  });
}
