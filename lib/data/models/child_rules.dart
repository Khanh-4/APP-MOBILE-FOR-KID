import 'package:flutter/foundation.dart';

/// Khung giờ cấm (FR-08) ở dạng phụ huynh chỉnh sửa và lưu lên Firestore.
///
/// Cùng định dạng với `Schedule.fromMap` của rule engine (lib/domain):
/// [days] theo ISO (1 = thứ Hai ... 7 = Chủ nhật) là ngày khung giờ BẮT ĐẦU;
/// [end] sớm hơn [start] nghĩa là khung kéo qua nửa đêm.
@immutable
class RuleSchedule {
  const RuleSchedule({
    required this.name,
    required this.days,
    required this.start,
    required this.end,
  });

  final String name;
  final Set<int> days;

  /// Giờ dạng `HH:mm`.
  final String start;
  final String end;

  bool get isOvernight => end.compareTo(start) < 0;

  Map<String, Object?> toMap() => {
    'name': name,
    'days': days.toList()..sort(),
    'start': start,
    'end': end,
  };

  /// `null` khi sai định dạng (giống rule engine: bỏ cả khung).
  static RuleSchedule? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final days = raw['days'];
    final start = raw['start'];
    final end = raw['end'];
    if (days is! List || start is! String || end is! String) return null;
    if (!_timePattern.hasMatch(start) || !_timePattern.hasMatch(end)) {
      return null;
    }
    final parsedDays = <int>{
      for (final d in days)
        if (d is num && d >= 1 && d <= 7) d.toInt(),
    };
    final name = raw['name'];
    return RuleSchedule(
      name: name is String ? name : '',
      days: parsedDays,
      start: start,
      end: end,
    );
  }

  static final _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  RuleSchedule copyWith({
    String? name,
    Set<int>? days,
    String? start,
    String? end,
  }) => RuleSchedule(
    name: name ?? this.name,
    days: days ?? this.days,
    start: start ?? this.start,
    end: end ?? this.end,
  );

  @override
  bool operator ==(Object other) =>
      other is RuleSchedule &&
      other.name == name &&
      setEquals(other.days, days) &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode =>
      Object.hash(name, Object.hashAllUnordered(days), start, end);
}

/// Luật của một con, document `children/{childId}/rules/current`
/// (docs/04-data-model.md; FR-07, FR-08; người phụ trách: Hợp).
///
/// [toMap] ra đúng dạng mà `Rules.fromMap` (rule engine của máy con) đọc.
/// Các trường do luồng khác ghi (`bonus`, `approvedApps`) không nằm ở đây,
/// nên lưu luật không bao giờ xóa mất chúng (xem [editableFields]).
@immutable
class ChildRules {
  const ChildRules({
    this.dailyLimitMin = const {},
    this.appLimits = const {},
    this.blockedApps = const {},
    this.schedules = const [],
    this.appNames = const {},
  });

  static const empty = ChildRules();

  /// Khóa ngày trong Firestore, theo thứ tự `DateTime.weekday` (1..7).
  static const dayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

  /// Các trường màn hình luật được phép ghi đè khi lưu.
  static const editableFields = [
    'dailyLimitMin',
    'appLimits',
    'blockedApps',
    'schedules',
    'appNames',
  ];

  /// Giới hạn tổng theo thứ, khóa là `DateTime.weekday`; thiếu ngày nào thì
  /// ngày đó không giới hạn.
  final Map<int, int> dailyLimitMin;

  /// Giới hạn riêng từng app (tên gói → phút/ngày).
  final Map<String, int> appLimits;

  /// App bị chặn hẳn.
  final Set<String> blockedApps;

  final List<RuleSchedule> schedules;

  /// Tên hiển thị của các app đã thêm (tên gói → tên). Rule engine bỏ qua
  /// trường này; chỉ để phụ huynh đọc cho dễ.
  final Map<String, String> appNames;

  String appName(String packageName) => appNames[packageName] ?? packageName;

  Map<String, Object?> toMap() => {
    'dailyLimitMin': {
      for (final MapEntry(:key, :value) in dailyLimitMin.entries)
        dayKeys[key - 1]: value,
    },
    'appLimits': appLimits,
    'blockedApps': blockedApps.toList()..sort(),
    'schedules': [for (final s in schedules) s.toMap()],
    'appNames': appNames,
  };

  /// Đọc từ Firestore; trường sai kiểu bị bỏ qua thay vì làm hỏng cả bộ.
  factory ChildRules.fromMap(Map<String, Object?>? map) {
    if (map == null) return empty;
    final daily = map['dailyLimitMin'];
    final apps = map['appLimits'];
    final blocked = map['blockedApps'];
    final schedules = map['schedules'];
    final names = map['appNames'];
    return ChildRules(
      dailyLimitMin: {
        if (daily is Map)
          for (final MapEntry(:key, :value) in daily.entries)
            if (dayKeys.contains(key) && value is num)
              dayKeys.indexOf(key as String) + 1: value.toInt(),
      },
      appLimits: {
        if (apps is Map)
          for (final MapEntry(:key, :value) in apps.entries)
            if (key is String && value is num) key: value.toInt(),
      },
      blockedApps: {if (blocked is List) ...blocked.whereType<String>()},
      schedules: [
        if (schedules is List)
          for (final item in schedules) ?RuleSchedule.fromMap(item),
      ],
      appNames: {
        if (names is Map)
          for (final MapEntry(:key, :value) in names.entries)
            if (key is String && value is String) key: value,
      },
    );
  }

  ChildRules copyWith({
    Map<int, int>? dailyLimitMin,
    Map<String, int>? appLimits,
    Set<String>? blockedApps,
    List<RuleSchedule>? schedules,
    Map<String, String>? appNames,
  }) => ChildRules(
    dailyLimitMin: dailyLimitMin ?? this.dailyLimitMin,
    appLimits: appLimits ?? this.appLimits,
    blockedApps: blockedApps ?? this.blockedApps,
    schedules: schedules ?? this.schedules,
    appNames: appNames ?? this.appNames,
  );

  @override
  bool operator ==(Object other) =>
      other is ChildRules &&
      mapEquals(other.dailyLimitMin, dailyLimitMin) &&
      mapEquals(other.appLimits, appLimits) &&
      setEquals(other.blockedApps, blockedApps) &&
      listEquals(other.schedules, schedules) &&
      mapEquals(other.appNames, appNames);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(dailyLimitMin.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(appLimits.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(blockedApps),
    Object.hashAll(schedules),
    Object.hashAllUnordered(appNames.entries.map((e) => (e.key, e.value))),
  );
}
