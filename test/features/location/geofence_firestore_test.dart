import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/location/child_location_provider.dart';
import 'package:kidtime/features/location/firestore_child_location.dart';
import 'package:kidtime/features/location/geofence_tracker.dart';
import 'package:kidtime/features/settings/firestore_parent_notifications.dart';
import 'package:kidtime/features/settings/parent_notifications.dart';

void main() {
  test(
    'publishes location and both confirmed crossings to the parent',
    () async {
      final db = FakeFirebaseFirestore();
      final store = FirestoreChildLocation(db);
      final inboxSource = FirestoreParentNotifications(db);
      final inbox = ParentNotifications(isDemo: false);
      addTearDown(inbox.dispose);
      final tracker = GeofenceTracker();
      const center = ChildPosition(10.7815, 106.6992);
      final now = DateTime(2026, 12, 28, 14);

      await store.addZone(
        'child',
        const SafeZone(name: 'Trường', center: center, radiusMeters: 200),
      );
      tracker.setZones(await store.watchZones('child').first);
      final samples = [0.0, 202.0, 450.0, 450.0, 0.0];
      for (final (i, east) in samples.indexed) {
        final fix = ChildLocationFix(
          center.offset(east: east),
          at: now.add(Duration(seconds: i)),
          accuracy: 12,
        );
        final crossings = tracker.update(fix);
        expect(crossings.length, i == 2 || i == 4 ? 1 : 0);
        await store.publishFix('child', fix, crossings);
      }

      final fix = await store.watchLocation('child').first;
      expect(fix?.position.coordinates, center.coordinates);
      expect(fix?.at, now.add(const Duration(seconds: 4)));

      final events = await inboxSource.watchChild('child', 'Bé An').first;
      inbox.updateChildEvents('child', events);
      expect(inbox.notices.map((n) => n.type), [
        ParentNoticeType.zoneEntered,
        ParentNoticeType.zoneExited,
      ]);
      expect(inbox.zoneEventsFor('child').map((e) => e.zoneName), [
        'Trường',
        'Trường',
      ]);
    },
  );

  test('creating or editing a fence only establishes a new baseline', () {
    final tracker = GeofenceTracker();
    const center = ChildPosition(10.7815, 106.6992);
    final now = DateTime(2026, 12, 28, 14);
    ChildLocationFix fix(int seconds) => ChildLocationFix(
      center.offset(east: 300),
      at: now.add(Duration(seconds: seconds)),
      accuracy: 5,
    );
    expect(tracker.update(fix(0)), isEmpty);
    tracker.setZones(const [
      SafeZone(id: 'a', name: 'Trường', center: center, radiusMeters: 200),
    ]);
    expect(tracker.update(fix(1)), isEmpty);
    tracker.setZones(const [
      SafeZone(id: 'a', name: 'Trường', center: center, radiusMeters: 400),
    ]);
    expect(tracker.update(fix(2)), isEmpty);
  });
}
