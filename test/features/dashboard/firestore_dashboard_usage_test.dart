import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/dashboard/child_usage_today.dart';
import 'package:kidtime/features/dashboard/firestore_dashboard_usage.dart';

void main() {
  test(
    'reads usage and updates the daily limit when same-day bonus changes',
    () async {
      final db = FakeFirebaseFirestore();
      final child = db.collection('children').doc('an');
      final rules = child.collection('rules').doc('current');
      final today = DateTime(2026, 12, 21);
      final usage = child.collection('usage').doc('2026-12-21');
      await child.collection('usage').doc('2026-12-20').set({'totalMin': 400});
      await rules.set({
        'dailyLimitMin': {'mon': 60},
        'bonus': {'date': '2026-12-20', 'minutes': 99},
      });
      final iterator = StreamIterator<ChildUsageToday?>(
        FirestoreDashboardUsage(firestore: db).watchDay('an', today),
      );
      addTearDown(iterator.cancel);

      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current, isNull);
      await usage.set({
        'totalMin': 40,
        'apps': {
          'com.youtube': {'name': 'YouTube', 'min': 20},
          'com.browser': {'min': 8},
          'invalid': {'min': -3},
        },
      });
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current!.totalMinutes, 40);
      expect(iterator.current!.remainingMinutes, 20);
      expect(iterator.current!.topApps.map((app) => app.name), [
        'YouTube',
        'com.browser',
      ]);

      await rules.update({
        'bonus': {'date': '2026-12-21', 'minutes': 15},
      });
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current!.remainingMinutes, 35);
    },
  );

  test(
    'clamps remaining to zero and leaves it null without a daily limit',
    () async {
      final db = FakeFirebaseFirestore();
      final child = db.collection('children').doc('an');
      final rules = child.collection('rules').doc('current');
      final today = DateTime(2026, 12, 21);
      await child.collection('usage').doc('2026-12-21').set({'totalMin': 90});
      await rules.set({
        'dailyLimitMin': {'mon': 60},
      });

      final iterator = StreamIterator<ChildUsageToday?>(
        FirestoreDashboardUsage(firestore: db).watchDay('an', today),
      );
      addTearDown(iterator.cancel);

      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current!.remainingMinutes, 0);

      await rules.set({});
      expect(await iterator.moveNext(), isTrue);
      expect(iterator.current!.remainingMinutes, isNull);
    },
  );
}
