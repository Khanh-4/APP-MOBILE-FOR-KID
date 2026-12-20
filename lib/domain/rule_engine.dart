/// Bản Dart của `RuleEngine.kt` (máy con). Phía phụ huynh dùng để tính trước
/// "còn bao nhiêu phút" / "có đang bị khoá không" mà không cần native.
///
/// Hai bản PHẢI ra cùng kết quả: cả `test/domain/rule_engine_test.dart` lẫn
/// `RuleCasesTest.kt` chạy chung bộ ca `test/domain/rule_cases.json`. Sửa luật
/// thì thêm ca vào file đó trước, rồi sửa cả hai bản cho tới khi cùng xanh.
library;

import 'package:flutter/foundation.dart';

/// Lý do khoá; [wire] trùng `LockReason.wire` bên Kotlin và giá trị `reason`
/// của sự kiện `lock_shown` (docs/05-native-bridge.md).
enum LockReason {
  paused('paused'),
  schedule('schedule'),
  blocked('blocked'),
  newApp('new_app'),
  appLimit('app_limit'),
  dailyLimit('daily_limit');

  const LockReason(this.wire);

  final String wire;

  static LockReason? fromWire(String? wire) {
    for (final reason in values) {
      if (reason.wire == wire) return reason;
    }
    return null;
  }
}

/// Khung giờ cấm (FR-08). [days] theo ISO giống `DateTime.weekday`:
/// 1 = thứ Hai ... 7 = Chủ nhật, là ngày khung giờ BẮT ĐẦU.
/// [endMinute] < [startMinute] nghĩa là khung kéo qua nửa đêm.
@immutable
class Schedule {
  const Schedule({
    required this.name,
    required this.days,
    required this.startMinute,
    required this.endMinute,
  });

  final String name;
  final Set<int> days;

  /// Phút tính từ 00:00.
  final int startMinute;
  final int endMinute;

  /// `null` khi sai định dạng: bỏ cả khung, giống `Schedule.fromMap` (Kotlin).
  static Schedule? fromMap(Map<Object?, Object?> map) {
    final rawDays = map['days'];
    final start = _parseTime(map['start']);
    final end = _parseTime(map['end']);
    if (rawDays is! List || start == null || end == null) return null;
    final days = <int>{};
    for (final day in rawDays) {
      if (day is! num || day.toInt() < 1 || day.toInt() > 7) return null;
      days.add(day.toInt());
    }
    final name = map['name'];
    return Schedule(
      name: name is String ? name : '',
      days: days,
      startMinute: start,
      endMinute: end,
    );
  }

  bool isActive(DateTime now) {
    final time = now.hour * 60 + now.minute;
    final today = now.weekday;
    if (startMinute <= endMinute) {
      return days.contains(today) && time >= startMinute && time < endMinute;
    }
    // Qua đêm: phần tối thuộc hôm nay, phần sáng thuộc khung của hôm qua.
    final yesterday = today == DateTime.monday ? DateTime.sunday : today - 1;
    return (days.contains(today) && time >= startMinute) ||
        (days.contains(yesterday) && time < endMinute);
  }

  /// `HH:mm` (hoặc `HH:mm:ss`, giây bị bỏ) như `LocalTime.parse`.
  static int? _parseTime(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^(\d{2}):(\d{2})(?::(\d{2}))?$').firstMatch(value);
    if (match == null) return null;
    final hour = int.parse(match[1]!);
    final minute = int.parse(match[2]!);
    final second = match[3] == null ? 0 : int.parse(match[3]!);
    if (hour > 23 || minute > 59 || second > 59) return null;
    return hour * 60 + minute;
  }
}

/// Luật của một máy con: `children/{childId}/rules/current` cộng `paused`
/// (docs/04-data-model.md), cùng dạng Map với `updateRules`.
@immutable
class Rules {
  const Rules({
    this.dailyLimitMin = const {},
    this.appLimits = const {},
    this.blockedApps = const {},
    this.schedules = const [],
    this.bonusDate,
    this.bonusMinutes = 0,
    this.approvedApps = const {},
    this.paused = false,
  });

  static const none = Rules();

  static const _dayKeys = {
    'mon': DateTime.monday,
    'tue': DateTime.tuesday,
    'wed': DateTime.wednesday,
    'thu': DateTime.thursday,
    'fri': DateTime.friday,
    'sat': DateTime.saturday,
    'sun': DateTime.sunday,
  };

  /// Giới hạn tổng theo thứ (khoá là `DateTime.weekday`); thiếu ngày nào thì
  /// ngày đó không giới hạn tổng.
  final Map<int, int> dailyLimitMin;
  final Map<String, int> appLimits;
  final Set<String> blockedApps;
  final List<Schedule> schedules;

  /// Ngày (`yyyy-MM-dd`) được duyệt thêm giờ và số phút thêm (FR-11).
  final String? bonusDate;
  final int bonusMinutes;

  /// App mới cài đã được phụ huynh duyệt (FR-12).
  final Set<String> approvedApps;
  final bool paused;

  /// Trường sai kiểu bị bỏ qua thay vì làm hỏng cả bộ luật, giống Kotlin:
  /// thà áp thiếu một luật còn hơn không áp luật nào.
  factory Rules.fromMap(Map<Object?, Object?> map) {
    final daily = map['dailyLimitMin'];
    final apps = map['appLimits'];
    final blocked = map['blockedApps'];
    final schedules = map['schedules'];
    final bonus = map['bonus'];
    final approved = map['approvedApps'];
    final bonusDate = bonus is Map ? bonus['date'] : null;
    final bonusMinutes = bonus is Map ? bonus['minutes'] : null;
    return Rules(
      dailyLimitMin: {
        if (daily is Map)
          for (final MapEntry(:key, :value) in daily.entries)
            if (_dayKeys[key] != null && value is num)
              _dayKeys[key]!: value.toInt(),
      },
      appLimits: {
        if (apps is Map)
          for (final MapEntry(:key, :value) in apps.entries)
            if (key is String && value is num) key: value.toInt(),
      },
      blockedApps: {if (blocked is List) ...blocked.whereType<String>()},
      schedules: [
        if (schedules is List)
          for (final item in schedules)
            if (item is Map) ?Schedule.fromMap(item.cast<Object?, Object?>()),
      ],
      bonusDate: bonusDate is String ? bonusDate : null,
      bonusMinutes: bonusMinutes is num ? bonusMinutes.toInt() : 0,
      approvedApps: {if (approved is List) ...approved.whereType<String>()},
      paused: map['paused'] == true,
    );
  }
}

/// [lock] khác null: phải hiện màn khoá. [minutesLeft]: số phút còn lại nhỏ
/// nhất của app đang mở (giới hạn riêng hoặc tổng ngày), null nếu không giới hạn.
@immutable
class Decision {
  const Decision({this.lock, this.minutesLeft});

  final LockReason? lock;
  final int? minutesLeft;

  @override
  bool operator ==(Object other) =>
      other is Decision &&
      other.lock == lock &&
      other.minutesLeft == minutesLeft;

  @override
  int get hashCode => Object.hash(lock, minutesLeft);

  @override
  String toString() =>
      'Decision(lock: ${lock?.wire}, minutesLeft: $minutesLeft)';
}

abstract final class RuleEngine {
  /// Quyết định cho app [foreground] đang mở; null là màn hình chính, KidTime
  /// hoặc app được miễn: khi đó không bao giờ khoá. [newApps]: app máy con
  /// biết là mới cài sau khi bắt đầu giám sát (FR-12), chưa duyệt thì khoá.
  ///
  /// Thứ tự ưu tiên: tạm dừng > giờ cấm > app bị chặn > app mới chờ duyệt >
  /// giới hạn app > giới hạn ngày. Thêm giờ được duyệt hôm nay cộng vào cả hai loại giới hạn.
  static Decision decide({
    required Rules rules,
    required DateTime now,
    required int totalMin,
    required Map<String, int> appMin,
    required String? foreground,
    Set<String> newApps = const {},
  }) {
    if (foreground == null) return const Decision();
    if (rules.paused) {
      return const Decision(lock: LockReason.paused, minutesLeft: 0);
    }
    if (rules.schedules.any((s) => s.isActive(now))) {
      return const Decision(lock: LockReason.schedule, minutesLeft: 0);
    }
    if (rules.blockedApps.contains(foreground)) {
      return const Decision(lock: LockReason.blocked, minutesLeft: 0);
    }
    if (newApps.contains(foreground) &&
        !rules.approvedApps.contains(foreground)) {
      return const Decision(lock: LockReason.newApp, minutesLeft: 0);
    }

    final bonus = rules.bonusDate == _isoDate(now) ? rules.bonusMinutes : 0;
    final appLimit = rules.appLimits[foreground];
    final appLeft = appLimit == null
        ? null
        : appLimit + bonus - (appMin[foreground] ?? 0);
    final dailyLimit = rules.dailyLimitMin[now.weekday];
    final dailyLeft = dailyLimit == null ? null : dailyLimit + bonus - totalMin;

    if (appLeft != null && appLeft <= 0) {
      return const Decision(lock: LockReason.appLimit, minutesLeft: 0);
    }
    if (dailyLeft != null && dailyLeft <= 0) {
      return const Decision(lock: LockReason.dailyLimit, minutesLeft: 0);
    }
    final left = [?appLeft, ?dailyLeft];
    return Decision(
      minutesLeft: left.isEmpty ? null : left.reduce((a, b) => a < b ? a : b),
    );
  }

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
