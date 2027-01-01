import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/repositories/child_device_repository.dart';
import 'package:kidtime/data/repositories/firestore_child_device_repository.dart';
import 'package:kidtime/features/location/child_location_provider.dart';
import 'package:kidtime/features/location/child_sos_button.dart';
import 'package:kidtime/features/location/firestore_child_sos.dart';
import 'package:kidtime/features/pairing/child_pairing_gate.dart';
import 'package:kidtime/features/settings/firestore_parent_notifications.dart';
import 'package:kidtime/features/settings/parent_notifications.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('enables SOS offline and lets the latest send own its status', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final writes = <Map<String, dynamic>>[];
    final firstAck = Completer<void>();
    final secondAck = Completer<void>();
    const firstPosition = ChildPosition(10.7815, 106.6992);
    const secondPosition = ChildPosition(10.7825, 106.7002);
    const timeout = Duration(seconds: 2);
    final sender = FirestoreChildSos(
      firestore: db,
      locate: () async => writes.isEmpty ? firstPosition : secondPosition,
      write: (_, data) {
        writes.add(data);
        return writes.length == 1 ? firstAck.future : secondAck.future;
      },
      ackTimeout: timeout,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: const PairedChild('an')),
          Provider<ChildDeviceRepository>.value(
            value: FirestoreChildDeviceRepository(firestore: db),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(body: ChildSosButton(sender: sender)),
        ),
      ),
    );

    final button = find.byType(FilledButton);
    await tester.tap(button);
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.pump(timeout);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    expect(find.textContaining('Chưa có mạng'), findsOneWidget);

    await tester.tap(button);
    await tester.pump();
    expect(writes.map((write) => write['lat']), [10.7815, 10.7825]);

    firstAck.complete();
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    expect(find.textContaining('Đã gửi SOS'), findsNothing);

    await tester.pump(timeout);
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    expect(find.textContaining('Chưa có mạng'), findsOneWidget);

    secondAck.complete();
    await tester.pump();
    expect(find.textContaining(secondPosition.coordinates), findsOneWidget);
    expect(find.textContaining('Chưa có mạng'), findsNothing);
  });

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
