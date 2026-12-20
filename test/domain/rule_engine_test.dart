import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/domain/rule_engine.dart';

/// Chạy bộ ca dùng chung với Kotlin (`RuleCasesTest.kt`). Thêm ca mới vào
/// `rule_cases.json`, không viết ca riêng ở đây, để hai bản luôn khớp nhau.
void main() {
  final cases = (jsonDecode(
    File('test/domain/rule_cases.json').readAsStringSync(),
  ) as List<Object?>).cast<Map<String, Object?>>();

  test('shared rule cases are not empty', () {
    expect(cases, isNotEmpty);
  });

  for (final c in cases) {
    test(c['name']! as String, () {
      final expected = c['expect']! as Map<String, Object?>;

      final decision = RuleEngine.decide(
        rules: Rules.fromMap(c['rules']! as Map<String, Object?>),
        now: DateTime.parse(c['now']! as String),
        totalMin: c['totalMin']! as int,
        appMin: (c['apps']! as Map<String, Object?>).cast<String, int>(),
        foreground: c['foreground'] as String?,
        newApps: {...?(c['newApps'] as List<Object?>?)?.cast<String>()},
      );

      expect(
        decision,
        Decision(
          lock: LockReason.fromWire(expected['lock'] as String?),
          minutesLeft: expected['minutesLeft'] as int?,
        ),
      );
    });
  }

  test('wire values match the lock_shown contract', () {
    expect(LockReason.values.map((r) => r.wire), [
      'paused',
      'schedule',
      'blocked',
      'new_app',
      'app_limit',
      'daily_limit',
    ]);
  });
}
