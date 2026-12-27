import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/models/child_request.dart';
import '../dashboard/firestore_dashboard_usage.dart';
import 'usage_report.dart';

/// Reads the 14-day usage window used by the parent report screen (FR-15).
class FirestoreUsageReport {
  FirestoreUsageReport({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static final _dayKeyPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  Stream<UsageReport> watchReport(String childId, {required DateTime through}) {
    final end = DateTime.utc(through.year, through.month, through.day);
    final start = end.subtract(const Duration(days: 13));
    final startKey = ChildRequest.dayKey(start);
    final endKey = ChildRequest.dayKey(end);
    // Keep bounds in separate where() calls because fake_cloud_firestore
    // evaluates multiple bounds in one call with else-if branches.
    return _firestore
        .collection('children')
        .doc(childId)
        .collection('usage')
        .where(FieldPath.documentId, isGreaterThanOrEqualTo: startKey)
        .where(FieldPath.documentId, isLessThanOrEqualTo: endKey)
        .snapshots()
        .map((snapshot) => _toReport(snapshot.docs, end));
  }

  /// Parses a `yyyy-MM-dd` document ID, returning null for invalid calendar dates.
  static DateTime? parseDayKey(String id) {
    final match = _dayKeyPattern.firstMatch(id);
    if (match == null) return null;
    final year = int.parse(match[1]!);
    final month = int.parse(match[2]!);
    final day = int.parse(match[3]!);
    final date = DateTime.utc(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }

  UsageReport _toReport(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    DateTime end,
  ) {
    final records = <UsageDay>[];
    for (final doc in docs) {
      final date = parseDayKey(doc.id);
      if (date == null) continue;
      final data = doc.data();
      final total = FirestoreDashboardUsage.parseTotalMinutes(data['totalMin']);
      if (total == null) continue;
      records.add(
        UsageDay(
          date: date,
          totalMinutes: total,
          apps: FirestoreDashboardUsage.parseApps(data['apps']),
        ),
      );
    }
    return UsageReport(through: end, records: records);
  }
}
