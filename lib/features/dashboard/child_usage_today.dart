import 'package:flutter/foundation.dart';

@immutable
class AppUsage {
  const AppUsage({required this.name, required this.minutes});

  final String name;
  final int minutes;

  @override
  bool operator ==(Object other) =>
      other is AppUsage && other.name == name && other.minutes == minutes;

  @override
  int get hashCode => Object.hash(name, minutes);
}

/// Daily usage and allowance for the parent dashboard (FR-06).
@immutable
class ChildUsageToday {
  ChildUsageToday({
    required this.totalMinutes,
    required Iterable<AppUsage> apps,
    this.allowedMinutes,
    this.isFromCache = false,
  }) : apps = List.unmodifiable(apps);

  final int totalMinutes;
  final int? allowedMinutes;
  final bool isFromCache;
  final List<AppUsage> apps;

  int? get remainingMinutes {
    final allowance = allowedMinutes;
    if (allowance == null) return null;
    final remaining = allowance - totalMinutes;
    return remaining > 0 ? remaining : 0;
  }

  List<AppUsage> get topApps {
    final ranked = apps.where((app) => app.minutes > 0).toList()
      ..sort((a, b) {
        final byMinutes = b.minutes.compareTo(a.minutes);
        return byMinutes == 0 ? a.name.compareTo(b.name) : byMinutes;
      });
    return ranked.take(5).toList(growable: false);
  }

  @override
  bool operator ==(Object other) =>
      other is ChildUsageToday &&
      other.totalMinutes == totalMinutes &&
      other.allowedMinutes == allowedMinutes &&
      other.isFromCache == isFromCache &&
      listEquals(other.apps, apps);

  @override
  int get hashCode => Object.hash(
    totalMinutes,
    allowedMinutes,
    isFromCache,
    Object.hashAll(apps),
  );
}
