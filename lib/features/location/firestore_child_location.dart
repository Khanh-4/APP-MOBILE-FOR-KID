import 'package:cloud_firestore/cloud_firestore.dart';

import 'child_location_provider.dart';
import 'geofence_tracker.dart';

class FirestoreChildLocation {
  FirestoreChildLocation([FirebaseFirestore? firestore])
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _child(String id) =>
      _firestore.collection('children').doc(id);

  CollectionReference<Map<String, dynamic>> _zones(String id) =>
      _child(id).collection('geofences');

  DocumentReference<Map<String, dynamic>> _current(String id) =>
      _child(id).collection('location').doc('current');

  Stream<ChildLocationFix?> watchLocation(String id) =>
      _current(id).snapshots().map((snapshot) {
        final data = snapshot.data();
        final position = readPosition(data);
        final at = data?['measuredAt'] ?? data?['updatedAt'];
        final accuracy = data?['accuracy'];
        if (position == null || at is! Timestamp) return null;
        return ChildLocationFix(
          position,
          at: at.toDate(),
          accuracy: accuracy is num && accuracy.isFinite && accuracy >= 0
              ? accuracy.toDouble()
              : 0,
        );
      });

  Stream<List<SafeZone>> watchZones(String id) => _zones(id).snapshots().map(
    (snapshot) =>
        [for (final doc in snapshot.docs) ?_readZone(doc.id, doc.data())]
          ..sort((a, b) => a.name.compareTo(b.name)),
  );

  Future<void> addZone(String id, SafeZone zone) async {
    await _zones(id).add({
      'name': zone.name,
      'lat': zone.center.latitude,
      'lng': zone.center.longitude,
      'radiusM': zone.radiusMeters,
    });
  }

  Future<void> publishFix(
    String id,
    ChildLocationFix fix,
    List<ZoneCrossing> crossings,
  ) {
    final batch = _firestore.batch();
    final coordinates = {
      'lat': fix.position.latitude,
      'lng': fix.position.longitude,
    };
    batch.set(_current(id), {
      ...coordinates,
      'accuracy': fix.accuracy,
      'measuredAt': Timestamp.fromDate(fix.at),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    for (final crossing in crossings) {
      batch.set(_child(id).collection('events').doc(), {
        ...coordinates,
        'type': crossing.entered ? 'geofence_enter' : 'geofence_exit',
        'geofenceId': crossing.zone.id,
        'geofenceName': crossing.zone.name,
        'at': Timestamp.fromDate(fix.at),
        'createdAt': FieldValue.serverTimestamp(),
        'seen': false,
      });
    }
    return batch.commit();
  }

  static ChildPosition? readPosition(Map<String, dynamic>? data) {
    final lat = data?['lat'];
    final lng = data?['lng'];
    if (lat is num &&
        lng is num &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180) {
      return ChildPosition(lat.toDouble(), lng.toDouble());
    }
    return null;
  }

  static SafeZone? _readZone(String id, Map<String, dynamic> data) {
    final name = data['name'];
    final radius = data['radiusM'];
    final center = readPosition(data);
    if (name is! String ||
        name.trim().isEmpty ||
        center == null ||
        radius is! int ||
        radius < 1) {
      return null;
    }
    return SafeZone(
      id: id,
      name: name.trim(),
      center: center,
      radiusMeters: radius,
    );
  }
}
