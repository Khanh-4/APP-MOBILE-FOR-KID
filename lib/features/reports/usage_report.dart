import '../dashboard/child_usage_today.dart';

/// One child device's daily usage, using the device's calendar date.
class UsageDay {
  UsageDay({
    required this.date,
    required this.totalMinutes,
    required Iterable<AppUsage> apps,
  }) : apps = List.unmodifiable(apps);

  final DateTime date;
  final int totalMinutes;
  final List<AppUsage> apps;
}

class UsageWeek {
  UsageWeek(this.start, List<UsageDay?> days) : days = List.unmodifiable(days);

  final DateTime start;
  final List<UsageDay?> days;

  DateTime dateAt(int index) => start.add(Duration(days: index));

  bool get hasData => days.any((day) => day != null);

  int get totalMinutes =>
      days.fold(0, (total, day) => total + (day?.totalMinutes ?? 0));

  List<AppUsage> get apps {
    final totals = <String, int>{};
    for (final day in days.whereType<UsageDay>()) {
      for (final app in day.apps) {
        if (app.minutes > 0) {
          totals.update(
            app.name,
            (total) => total + app.minutes,
            ifAbsent: () => app.minutes,
          );
        }
      }
    }
    return [
      for (final entry in totals.entries)
        AppUsage(name: entry.key, minutes: entry.value),
    ]..sort((a, b) {
      final byMinutes = b.minutes.compareTo(a.minutes);
      return byMinutes == 0 ? a.name.compareTo(b.name) : byMinutes;
    });
  }
}

class UsageReport {
  factory UsageReport({
    required DateTime through,
    required Iterable<UsageDay> records,
  }) {
    final end = _date(through);
    final byDate = {for (final record in records) _date(record.date): record};

    UsageWeek weekEnding(DateTime lastDay) {
      final start = lastDay.subtract(const Duration(days: 6));
      return UsageWeek(start, [
        for (var i = 0; i < 7; i++) byDate[start.add(Duration(days: i))],
      ]);
    }

    return UsageReport._(
      current: weekEnding(end),
      previous: weekEnding(end.subtract(const Duration(days: 7))),
    );
  }

  const UsageReport._({required this.current, required this.previous});

  final UsageWeek current;
  final UsageWeek previous;

  int? get changeMinutes => current.hasData && previous.hasData
      ? current.totalMinutes - previous.totalMinutes
      : null;

  static DateTime _date(DateTime value) =>
      DateTime.utc(value.year, value.month, value.day);

  static UsageReport demo({
    required DateTime through,
    required Iterable<AppUsage> todayApps,
    required int todayMinutes,
  }) {
    final end = _date(through);
    const pastMinutes = [
      118,
      78,
      94,
      109,
      81,
      117,
      85,
      76,
      93,
      62,
      105,
      71,
      77,
    ];
    return UsageReport(
      through: end,
      records: [
        for (var i = 0; i < pastMinutes.length; i++)
          _demoDay(end.subtract(Duration(days: 13 - i)), pastMinutes[i]),
        UsageDay(date: end, totalMinutes: todayMinutes, apps: todayApps),
      ],
    );
  }

  static UsageDay _demoDay(DateTime date, int total) {
    final youtube = total ~/ 2;
    final roblox = total ~/ 3;
    return UsageDay(
      date: date,
      totalMinutes: total,
      apps: [
        AppUsage(name: 'YouTube', minutes: youtube),
        AppUsage(name: 'Roblox', minutes: roblox),
        AppUsage(name: 'Chrome', minutes: total - youtube - roblox),
      ],
    );
  }
}
