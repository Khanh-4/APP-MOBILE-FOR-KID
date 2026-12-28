import 'package:cloud_firestore/cloud_firestore.dart';

/// Only parents can write either copy under the existing Firestore rules.
class FirestorePinStore {
  FirestorePinStore([FirebaseFirestore? firestore])
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  DocumentReference<Map<String, dynamic>> _parent(String uid) =>
      _firestore.collection('users').doc(uid);

  DocumentReference<Map<String, dynamic>> _child(String id) => _firestore
      .collection('children')
      .doc(id)
      .collection('rules')
      .doc('security');

  Stream<String?> watchParentPin(String uid) =>
      _parent(uid).snapshots().map(_pin).distinct();

  Stream<String?> watchChildPin(String id) =>
      _child(id).snapshots().map(_pin).distinct();

  Future<String?> readChildPin(String id) async =>
      _pin(await _child(id).get(const GetOptions(source: Source.server)));

  Future<void> save({
    required String uid,
    required Iterable<String> children,
    required String? previous,
    required String verifier,
  }) async {
    await _firestore.runTransaction((transaction) async {
      if (_pin(await transaction.get(_parent(uid))) != previous) {
        throw StateError('The parent PIN has changed');
      }
      transaction.set(_parent(uid), {
        'pinHash': verifier,
      }, SetOptions(merge: true));
      for (final id in children) {
        transaction.set(_child(id), {
          'pinHash': verifier,
        }, SetOptions(merge: true));
      }
    });
  }

  /// Reads the current verifier inside the transaction so a concurrent change
  /// to the PIN cannot leave a newly added child with an outdated copy.
  Future<void> syncChildren(String uid, Set<String> ids) async {
    await _firestore.runTransaction((transaction) async {
      final verifier = _pin(await transaction.get(_parent(uid)));
      if (verifier == null) return;
      for (final id in ids) {
        transaction.set(_child(id), {
          'pinHash': verifier,
        }, SetOptions(merge: true));
      }
    });
  }

  static String? _pin(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final value = snapshot.data()?['pinHash'];
    return value is String && value.isNotEmpty ? value : null;
  }
}
