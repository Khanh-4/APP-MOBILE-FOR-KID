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
