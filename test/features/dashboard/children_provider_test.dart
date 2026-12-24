import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/child_repository.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/features/dashboard/children_provider.dart';
import 'package:kidtime/features/dashboard/firestore_dashboard_usage.dart';
import 'package:kidtime/features/reports/firestore_usage_report.dart';
import 'package:mocktail/mocktail.dart';

class _MockChildRepository extends Mock implements ChildRepository {}

void main() {
  const child = ChildProfile(
    id: 'a',
    parentUid: 'p1',
    name: 'An',
    birthYear: 2016,
    deviceName: 'Phone',
  );

  test('starts loading, then exposes children from the repository', () async {
    final repo = FakeChildRepository(seed: const [child]);
    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');

    expect(provider.isLoading, isTrue);
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.children, [child]);
    provider.dispose();
    await repo.dispose();
  });

  test('togglePause flips paused through the repository', () async {
    final repo = FakeChildRepository(seed: const [child]);
    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');
    await pumpEventQueue();

    await provider.togglePause(provider.children.single);
    await pumpEventQueue();

    expect(provider.children.single.paused, isTrue);
    provider.dispose();
    await repo.dispose();
  });

  test('shows an error message when the stream fails', () async {
    final repo = _MockChildRepository();
    when(() => repo.watchChildren(any()))
        .thenAnswer((_) => Stream.error(StateError('offline')));

    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.errorMessage, isNotNull);
    provider.dispose();
  });

  test('shows an error message when togglePause fails', () async {
    final repo = _MockChildRepository();
    when(() => repo.watchChildren(any()))
        .thenAnswer((_) => Stream.value(const [child]));
    when(
      () => repo.setPaused(
        childId: any(named: 'childId'),
        paused: any(named: 'paused'),
      ),
    ).thenThrow(StateError('denied'));

    final provider = ChildrenProvider(repository: repo, parentUid: 'p1');
    await pumpEventQueue();
    await provider.togglePause(child);

    expect(provider.errorMessage, isNotNull);
    provider.dispose();
  });

  test(
    'watches live daily usage and builds a report loader from Firestore',
    () async {
      final db = FakeFirebaseFirestore();
      final now = DateTime(2026, 12, 24, 13); // Thursday
      final childDoc = db.collection('children').doc('a');
      await childDoc.collection('rules').doc('current').set({
        'dailyLimitMin': {'thu': 60},
      });
      await childDoc.collection('usage').doc('2026-12-24').set({
        'totalMin': 25,
        'apps': {
          'com.clock': {'name': 'Clock', 'min': 10},
        },
      });

      final repo = FakeChildRepository(seed: const [child]);
      final provider = ChildrenProvider(
        repository: repo,
        parentUid: 'p1',
        firestoreUsage: FirestoreDashboardUsage(firestore: db),
        firestoreReport: FirestoreUsageReport(firestore: db),
        clock: () => now,
      );
      addTearDown(() async {
        provider.dispose();
        await repo.dispose();
      });
      await pumpEventQueue();

      final usage = provider.usageTodayFor('a');
      expect(usage, isNotNull);
      expect(usage!.totalMinutes, 25);
      expect(usage.allowedMinutes, 60);
      expect(usage.remainingMinutes, 35);
      expect(usage.apps.single.name, 'Clock');
      expect(usage.apps.single.minutes, 10);
      expect(provider.usageStatusMessageFor('a'), isNull);

      final loader = provider.reportLoaderFor('a');
      expect(loader, isNotNull);
      final report = await loader!().first;
      expect(report.current.totalMinutes, 25);
      expect(report.current.apps.single.name, 'Clock');
    },
  );
}
