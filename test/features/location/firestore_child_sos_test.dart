import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/location/child_location_provider.dart';
import 'package:kidtime/features/location/firestore_child_sos.dart';
import 'package:kidtime/features/settings/firestore_parent_notifications.dart';
import 'package:kidtime/features/settings/parent_notifications.dart';

void main() {
  test('delivers SOS coordinates to the parent inbox and dashboard', () async {
    final db = FakeFirebaseFirestore();
    const position = ChildPosition(10.7815, 106.6992);
    final sender = FirestoreChildSos(
      firestore: db,
      locate: () async => position,
    );
    final reader = FirestoreParentNotifications(db);
    final inbox = ParentNotifications(isDemo: false);
    addTearDown(inbox.dispose);

    expect(await sender.send('child'), same(position));
    final notices = await reader.watchChild('child', 'Bé An').first;
    final notice = notices.single;
    expect(notice.type, ParentNoticeType.sos);
    expect(notice.isRead, isFalse);
    expect(notice.message, contains('10.78150, 106.69920'));

    inbox.updateChildEvents('child', notices);
    expect(
      inbox.latestUnreadSos('child')?.position?.coordinates,
      position.coordinates,
    );
    await reader.markSeen([notice.id]);
    inbox.updateChildEvents(
      'child',
      await reader.watchChild('child', 'Bé An').first,
    );
    expect(inbox.latestUnreadSos('child'), isNull);
  });

  test('reports a queued alert when the server does not answer', () async {
    final writes = <Map<String, dynamic>>[];
    final sender = FirestoreChildSos(
      firestore: FakeFirebaseFirestore(),
      locate: () async => null,
      // Mất mạng: Firestore giữ bản ghi trong máy, Future không bao giờ xong.
      write: (_, data) {
        writes.add(data);
        return Completer<void>().future;
      },
      ackTimeout: const Duration(milliseconds: 20),
    );

    await expectLater(sender.send('child'), throwsA(isA<TimeoutException>()));
    expect(writes.single['type'], 'sos');
  });

  test('reports success when the same queued SOS is acknowledged', () async {
    final acknowledgement = Completer<void>();
    final queued = Completer<void>();
    var writes = 0;
    const position = ChildPosition(10.7815, 106.6992);
    final sender = FirestoreChildSos(
      firestore: FakeFirebaseFirestore(),
      locate: () async => position,
      write: (_, _) {
        writes++;
        return acknowledgement.future;
      },
      ackTimeout: Duration.zero,
    );

    final result = sender.send('child', onQueued: queued.complete);
    await queued.future;
    acknowledgement.complete();
    expect(await result, same(position));
    expect(writes, 1);
  });

  test('does not wait forever for the location', () async {
    final db = FakeFirebaseFirestore();
    final sender = FirestoreChildSos(
      firestore: db,
      // Con chưa trả lời hộp thoại xin quyền vị trí.
      locate: () => Completer<ChildPosition?>().future,
      locateTimeout: const Duration(milliseconds: 20),
    );

    expect(await sender.send('child'), isNull);
    expect((await db.collection('children/child/events').get()).size, 1);
  });

  test('still sends the alert if the location service fails', () async {
    final db = FakeFirebaseFirestore();
    final sender = FirestoreChildSos(
      firestore: db,
      locate: () async => throw StateError('GPS unavailable'),
    );
    final reader = FirestoreParentNotifications(db);

    expect(await sender.send('child'), isNull);
    final notices = await reader.watchChild('child', 'Bé An').first;
    expect(notices.single.type, ParentNoticeType.sos);
    expect(notices.single.sosAlert?.position, isNull);
    expect(notices.single.message, contains('Chưa có vị trí'));
  });
}
