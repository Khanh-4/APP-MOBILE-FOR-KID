import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/models/child_request.dart';
import '../../domain/rule_engine.dart';
import 'child_usage_today.dart';

/// Reads the two documents used to render a paired child's dashboard.
class FirestoreDashboardUsage {
  FirestoreDashboardUsage({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<ChildUsageToday?> watchDay(String childId, DateTime day) {
    final dayKey = ChildRequest.dayKey(day);
    final child = _firestore.collection('children').doc(childId);
    return Stream.multi((controller) {
      Map<String, dynamic>? usage;
      var receivedUsage = false;
      Rules? rules;
      var usageIsLocal = true;
      var rulesAreLocal = true;

      void emit() {
        final currentRules = rules;
        if (!receivedUsage || currentRules == null) return;
        controller.add(
          _toUsage(
            usage,
            currentRules,
            day,
            dayKey,
            usageIsLocal || rulesAreLocal,
          ),
        );
      }

      final usageSubscription = child
          .collection('usage')
          .doc(dayKey)
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
            usage = snapshot.data();
            receivedUsage = true;
            usageIsLocal =
                snapshot.metadata.isFromCache ||
                snapshot.metadata.hasPendingWrites;
            emit();
          }, onError: controller.addError);
      final rulesSubscription = child
          .collection('rules')
          .doc('current')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
            rules = Rules.fromMap(snapshot.data() ?? const {});
            rulesAreLocal =
                snapshot.metadata.isFromCache ||
                snapshot.metadata.hasPendingWrites;
            emit();
          }, onError: controller.addError);
      controller.onCancel = () async {
        await Future.wait([
          usageSubscription.cancel(),
          rulesSubscription.cancel(),
        ]);
      };
    });
  }

  ChildUsageToday? _toUsage(
    Map<String, dynamic>? data,
    Rules rules,
    DateTime day,
    String dayKey,
    bool isFromCache,
  ) {
    final total = parseTotalMinutes(data?['totalMin']);
    if (total == null) return null;

    final limit = rules.dailyLimitMin[day.weekday];
    final bonus = rules.bonusDate == dayKey ? rules.bonusMinutes : 0;
    return ChildUsageToday(
      totalMinutes: total,
      allowedMinutes: limit == null ? null : limit + bonus,
      isFromCache: isFromCache,
      apps: parseApps(data?['apps']),
    );
  }

  /// Parses `totalMin` from a daily usage document, rejecting invalid values.
  static int? parseTotalMinutes(Object? raw) {
    if (raw is! num || !raw.isFinite || raw < 0) return null;
    return raw.toInt();
  }

  /// Parses the `apps` map from a daily usage document, skipping invalid rows.
  static List<AppUsage> parseApps(Object? rawApps) {
    if (rawApps is! Map) return const [];
    return [
      for (final MapEntry(:key, :value) in rawApps.entries)
        ?_appUsage(key, value),
    ];
  }

  static AppUsage? _appUsage(Object? packageName, Object? data) {
    if (packageName is! String || data is! Map) return null;
    final minutes = data['min'];
    if (minutes is! num || !minutes.isFinite || minutes < 0) return null;
    final name = data['name'];
    return AppUsage(
      name: name is String && name.trim().isNotEmpty
          ? name.trim()
          : packageName,
      minutes: minutes.toInt(),
    );
  }
}
