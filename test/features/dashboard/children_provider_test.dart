import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/child_repository.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/features/dashboard/children_provider.dart';
import 'package:kidtime/features/dashboard/firestore_dashboard_usage.dart';
import 'package:kidtime/features/reports/firestore_usage_report.dart';
import 'package:kidtime/features/settings/firestore_parent_notifications.dart';
import 'package:kidtime/features/settings/parent_notifications.dart';
import 'package:mocktail/mocktail.dart';

class _MockChildRepository extends Mock implements ChildRepository {}

/// Refuses the events of a child the server has not saved yet, as the
/// security rules do.
class _DenyUnsavedChild extends FirestoreParentNotifications {
  _DenyUnsavedChild(super.firestore);

  bool saved = false;

  @override
  Stream<List<ParentNotice>> watchChild(String childId, String childName) =>
      saved
      ? super.watchChild(childId, childName)
      : Stream.error(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
          ),
        );
}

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

  test('reports a child offline only once the server confirms it', () async {
    final now = DateTime(2026, 12, 28, 19);
    final repo = _MockChildRepository();
    final updates = StreamController<List<ChildProfile>>();
    when(() => repo.watchChildren('p1')).thenAnswer((_) => updates.stream);
    final provider = ChildrenProvider(
      repository: repo,
      parentUid: 'p1',
      clock: () => now,
    );
    addTearDown(() async {
      provider.dispose();
      await updates.close();
    });
    final stale = child.copyWith(
      lastSeen: now.subtract(const Duration(hours: 8)),
      fromCache: true,
    );

    // Reopening the app: Firestore replays last night's copy first.
    updates.add([stale]);
    await pumpEventQueue();
    expect(provider.notifications.notices, isEmpty);

    updates.add([
      child.copyWith(lastSeen: now.subtract(const Duration(minutes: 6))),
    ]);
    await pumpEventQueue();
    expect(provider.notifications.notices, isEmpty);

    // The server agrees the child has been away: now it is a real alert.
    updates.add([stale.copyWith(fromCache: false)]);
    await pumpEventQueue();
    expect(
      provider.notifications.notices.single.type,
      ParentNoticeType.offline,
    );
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
    'receives only this parent’s child events and persists read state',
    () async {
      final db = FakeFirebaseFirestore();
      final repo = FakeChildRepository(seed: const [child]);
      final provider = ChildrenProvider(
        repository: repo,
        parentUid: 'p1',
        firestoreNotifications: FirestoreParentNotifications(db),
      );
      addTearDown(() async {
        provider.dispose();
        await repo.dispose();
      });

      await pumpEventQueue();
      expect(provider.notifications.notices, isEmpty);
      final occurredAt = DateTime(2026, 12, 24, 10);
      final lost = db.doc('children/a/events/lost');
      final restored = db.doc('children/a/events/restored');
      await lost.set({
        'type': 'permission_lost',
        'missing': ['usage'],
        'at': Timestamp.fromDate(occurredAt),
        'createdAt': Timestamp.fromDate(
          occurredAt.add(const Duration(hours: 1)),
        ),
        'seen': false,
      });
      await restored.set({
        'type': 'permission_restored',
        'missing': ['overlay'],
        'createdAt': Timestamp.fromDate(
          occurredAt.add(const Duration(minutes: 5)),
        ),
        'seen': false,
      });
      await db
          .doc('children/other/events/lost')
          .set((await lost.get()).data()!);
      await pumpEventQueue();

      final inbox = provider.notifications;
      expect(inbox.unreadCount, 2);
      expect(inbox.notices.map((notice) => notice.type), [
        ParentNoticeType.permissionRestored,
        ParentNoticeType.permissionLost,
      ]);
      expect(inbox.notices.last.createdAt, occurredAt);
      expect(inbox.notices.last.message, contains('quyền truy cập sử dụng'));
      expect(inbox.notices.first.message, contains('hiển thị đè'));
      inbox.markRead(lost.path);
      await pumpEventQueue();
      expect((await lost.get()).data()?['seen'], isTrue);
      expect(inbox.unreadCount, 1);
      inbox.markAllRead();
      await pumpEventQueue();
      expect((await restored.get()).data()?['seen'], isTrue);
      expect(inbox.unreadCount, 0);
    },
  );

  test(
    'a child added while the app is open sends events once paired',
    () async {
      final db = FakeFirebaseFirestore();
      final source = _DenyUnsavedChild(db);
      final repo = _MockChildRepository();
      final updates = StreamController<List<ChildProfile>>();
      when(() => repo.watchChildren('p1')).thenAnswer((_) => updates.stream);
      final provider = ChildrenProvider(
        repository: repo,
        parentUid: 'p1',
        firestoreNotifications: source,
      );
      addTearDown(() async {
        provider.dispose();
        await updates.close();
      });

      const added = ChildProfile(
        id: 'new',
        parentUid: 'p1',
        name: 'Bé Mới',
        birthYear: 2016,
      );
      updates.add([added]);
      await pumpEventQueue();
      source.saved = true;
      updates.add([added.copyWith(deviceUid: 'd1')]);
      await pumpEventQueue();
      await db.doc('children/new/events/lost').set({
        'type': 'permission_lost',
        'missing': ['usage'],
        'createdAt': Timestamp.fromDate(DateTime(2026, 12, 28, 10)),
        'seen': false,
      });
      await pumpEventQueue();

      expect(provider.notifications.syncError, isNull);
      expect(provider.notifications.unreadCount, 1);
    },
  );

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

      final usageDoc = childDoc.collection('usage').doc('2026-12-24');
      await usageDoc.update({'totalMin': 55});
      await pumpEventQueue();
      expect(provider.notifications.notices.single.message, contains('5 phút'));
      provider.notifications.markAllRead();
      await usageDoc.update({'totalMin': 57});
      await pumpEventQueue();
      expect(provider.notifications.notices, hasLength(1));
      expect(provider.notifications.unreadCount, 0);
    },
  );
}
