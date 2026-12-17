import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/pair_code.dart';
import 'pairing_repository.dart';

/// [PairingRepository] trên Firestore: collection `pairCodes` và các trường
/// `deviceUid`, `deviceName` của `children/{childId}`.
class FirestorePairingRepository implements PairingRepository {
  FirestorePairingRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _codes =>
      _db.collection('pairCodes');

  @override
  Future<PairCode> createCode({
    required String parentUid,
    required String childId,
  }) async {
    final expiresAt = DateTime.now().add(PairCode.lifetime);
    // Mã 6 ký tự có ~887 triệu khả năng; vẫn thử lại nếu trùng mã đang sống.
    for (var attempt = 0; attempt < 5; attempt++) {
      final code = PairCode.generate();
      final ref = _codes.doc(code);
      final created = await _db.runTransaction((tx) async {
        if ((await tx.get(ref)).exists) return false;
        tx.set(ref, {
          'parentUid': parentUid,
          'childId': childId,
          'expiresAt': Timestamp.fromDate(expiresAt),
        });
        return true;
      });
      if (created) {
        return PairCode(
          code: code,
          parentUid: parentUid,
          childId: childId,
          expiresAt: expiresAt,
        );
      }
    }
    throw StateError('Không tạo được mã liên kết');
  }

  @override
  Stream<PairCode?> watchCode(String code) {
    return _codes
        .doc(code)
        .snapshots()
        .map((s) => s.exists ? fromDocument(s.id, s.data()!) : null);
  }

  @override
  Future<void> completePairing(PairCode code) async {
    final deviceUid = code.deviceUid;
    if (deviceUid == null) throw StateError('Mã chưa được quét');
    final batch = _db.batch()
      ..update(_db.collection('children').doc(code.childId), {
        'deviceUid': deviceUid,
        'deviceName': code.deviceName,
        'pairedAt': FieldValue.serverTimestamp(),
      })
      ..delete(_codes.doc(code.code));
    await batch.commit();
  }

  @override
  Future<void> deleteCode(String code) => _codes.doc(code).delete();

  @override
  Future<PairCode> claimCode({
    required String code,
    required String deviceUid,
    required String deviceName,
  }) async {
    final ref = _codes.doc(code);
    final snapshot = await ref.get();
    if (!snapshot.exists) throw const PairingFailure(PairingError.notFound);
    final pair = fromDocument(snapshot.id, snapshot.data()!);
    if (pair.isExpired(DateTime.now())) {
      throw const PairingFailure(PairingError.expired);
    }
    if (pair.isClaimed) throw const PairingFailure(PairingError.alreadyUsed);

    await ref.update({'deviceUid': deviceUid, 'deviceName': deviceName});
    return pair.copyWith(deviceUid: deviceUid, deviceName: deviceName);
  }

  @override
  Future<bool> isPairedWith({
    required String childId,
    required String deviceUid,
  }) async {
    try {
      final snapshot = await _db.collection('children').doc(childId).get();
      return snapshot.data()?['deviceUid'] == deviceUid;
    } on FirebaseException catch (e) {
      // Security Rules chặn đọc khi máy này chưa được gán: coi như chưa liên kết.
      if (e.code == 'permission-denied') return false;
      rethrow;
    }
  }

  static PairCode fromDocument(String code, Map<String, dynamic> data) {
    final expiresAt = data['expiresAt'];
    return PairCode(
      code: code,
      parentUid: data['parentUid'] as String? ?? '',
      childId: data['childId'] as String? ?? '',
      expiresAt: expiresAt is Timestamp
          ? expiresAt.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0),
      deviceUid: data['deviceUid'] as String?,
      deviceName: data['deviceName'] as String?,
    );
  }
}
