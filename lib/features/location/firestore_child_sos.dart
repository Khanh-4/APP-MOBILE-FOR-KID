import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';

import 'child_location_provider.dart';

class FirestoreChildSos {
  FirestoreChildSos({
    FirebaseFirestore? firestore,
    Future<ChildPosition?> Function()? locate,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _locate = locate ?? _currentPosition;

  final FirebaseFirestore _firestore;
  final Future<ChildPosition?> Function() _locate;

  /// Resolves after Firestore acknowledges the write. Missing GPS must not
  /// prevent an alert from reaching the parent.
  Future<ChildPosition?> send(String childId) async {
    ChildPosition? position;
    try {
      position = await _locate();
    } catch (_) {
      // The location service can be disabled or fail to obtain a fix.
    }
    await _firestore
        .collection('children')
        .doc(childId)
        .collection('events')
        .add({
          'type': 'sos',
          'createdAt': FieldValue.serverTimestamp(),
          'seen': false,
          if (position != null) ...{
            'lat': position.latitude,
            'lng': position.longitude,
          },
        });
    return position;
  }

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
