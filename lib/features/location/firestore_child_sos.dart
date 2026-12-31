import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import 'child_location_provider.dart';

class FirestoreChildSos {
  FirestoreChildSos({
    FirebaseFirestore? firestore,
    Future<ChildPosition?> Function()? locate,
    this._write,
    this.locateTimeout = const Duration(seconds: 15),
    this.ackTimeout = const Duration(seconds: 10),
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _locate = locate ?? _currentPosition;

  final FirebaseFirestore _firestore;

  /// Replaces the Firestore write in tests.
  final Future<void> Function(String childId, Map<String, dynamic> data)?
  _write;

  /// Covers the permission dialog too, which has no time limit of its own.
  final Duration locateTimeout;
  final Duration ackTimeout;
  final Future<ChildPosition?> Function() _locate;

  /// Resolves after Firestore acknowledges the write. Missing GPS must not
  /// prevent an alert from reaching the parent.
  ///
  /// If the acknowledgement times out, [onQueued] can show a waiting state
  /// while the same write stays queued. Without it, the timeout is reported.
  Future<ChildPosition?> send(
    String childId, {
    void Function()? onQueued,
  }) async {
    ChildPosition? position;
    try {
      position = await _locate().timeout(locateTimeout);
    } catch (_) {
      // The location service can be disabled or fail to obtain a fix.
    }
    final write = (_write ?? _addEvent)(childId, {
      'type': 'sos',
      'createdAt': FieldValue.serverTimestamp(),
      'seen': false,
      if (position != null) ...{
        'lat': position.latitude,
        'lng': position.longitude,
      },
    });
    try {
      await write.timeout(ackTimeout);
    } on TimeoutException {
      if (onQueued == null) rethrow;
      onQueued();
      await write;
    }
    return position;
  }

  Future<void> _addEvent(String childId, Map<String, dynamic> data) =>
      _firestore
          .collection('children')
          .doc(childId)
          .collection('events')
          .add(data);

  static Future<ChildPosition?> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      return null;
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 8),
      ),
    );
    return ChildPosition(position.latitude, position.longitude);
  }
}
