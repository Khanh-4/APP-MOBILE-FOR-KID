import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/reports/firestore_usage_report.dart';
import 'package:kidtime/features/reports/usage_report.dart';

void main() {
  test('reads 14-day window, aggregates apps, and compares weeks', () async {
    final db = FakeFirebaseFirestore();
    final usage = db.collection('children').doc('an').collection('usage');
    await usage.doc('2026-12-10').set({'totalMin': 999}); // too old
    await usage.doc('2026-12-11').set({'totalMin': 30}); // prev day 1
    await usage.doc('2026-12-17').set({'totalMin': 20}); // prev day 7
    await usage.doc('2026-12-18').set({
      'totalMin': 40,
      'apps': {
        'com.youtube': {'name': 'YouTube', 'min': 25},
        'com.browser': {'min': 15},
        'invalid': {'min': -5},
      },
    });
    await usage.doc('2026-12-24').set({
      'totalMin': 55,
      'apps': {
        'com.youtube': {'name': 'YouTube', 'min': 35},
        'com.clock': {'name': '  ', 'min': 10},
      },
    });
    await usage.doc('2026-12-25').set({'totalMin': 500}); // future
    await usage.doc('2026-02-30').set({
      'totalMin': 10,
    }); // invalid calendar date
    await usage.doc('notes').set({'totalMin': 10}); // invalid id

    final report = await FirestoreUsageReport(firestore: db)
        .watchReport('an', through: DateTime(2026, 12, 24, 15, 30))
        .first;

    expect(report.previous.start, DateTime.utc(2026, 12, 11));
    expect(report.previous.totalMinutes, 50);
    expect(report.current.start, DateTime.utc(2026, 12, 18));
    expect(report.current.totalMinutes, 95);
    expect(report.changeMinutes, 45);
    expect(report.current.apps.map((a) => '${a.name}:${a.minutes}'), [
      'YouTube:60',
      'com.browser:15',
      'com.clock:10',
    ]);
  });

  test(
    'ignores malformed totalMin and keeps zero distinct from missing',
    () async {
      final db = FakeFirebaseFirestore();
      final usage = db.collection('children').doc('an').collection('usage');
      await usage.doc('2026-12-22').set({'totalMin': -1});
      await usage.doc('2026-12-23').set({'apps': {}});
      await usage.doc('2026-12-24').set({'totalMin': 0});

      final report = await FirestoreUsageReport(firestore: db)
          .watchReport('an', through: DateTime(2026, 12, 24))
          .first;

      expect(report.current.hasData, isTrue);
      expect(report.current.totalMinutes, 0);
      expect(report.current.days.take(6).every((d) => d == null), isTrue);
      expect(report.current.days.last?.totalMinutes, 0);
      expect(report.previous.hasData, isFalse);
      expect(report.changeMinutes, isNull);
    },
  );

  test('updates realtime when a usage document changes', () async {
    final db = FakeFirebaseFirestore();
    final doc = db
        .collection('children')
        .doc('an')
        .collection('usage')
        .doc('2026-12-24');
    final iterator = StreamIterator<UsageReport>(
      FirestoreUsageReport(firestore: db)
          .watchReport('an', through: DateTime(2026, 12, 24)),
    );
    addTearDown(iterator.cancel);

    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.current.hasData, isFalse);

    await doc.set({
      'totalMin': 12,
      'apps': {
        'com.clock': {'name': 'Clock', 'min': 12},
      },
    });
    expect(await iterator.moveNext(), isTrue);
    expect(iterator.current.current.totalMinutes, 12);
    expect(iterator.current.current.apps.single.name, 'Clock');
    expect(iterator.current.previous.hasData, isFalse);
    expect(iterator.current.changeMinutes, isNull);
  });

  test('parseDayKey rejects invalid dates', () {
    expect(
      FirestoreUsageReport.parseDayKey('2026-12-24'),
      DateTime.utc(2026, 12, 24),
    );
    expect(FirestoreUsageReport.parseDayKey('2026-02-29'), isNull);
    expect(
      FirestoreUsageReport.parseDayKey('2024-02-29'),
      DateTime.utc(2024, 2, 29),
    );
    expect(FirestoreUsageReport.parseDayKey('2026-13-01'), isNull);
    expect(FirestoreUsageReport.parseDayKey('not-a-date'), isNull);
  });
}
