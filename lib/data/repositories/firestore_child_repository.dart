import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/child_profile.dart';
import 'child_repository.dart';

/// [ChildRepository] chạy thật trên Cloud Firestore, collection `children`
/// (docs/04-data-model.md).
class FirestoreChildRepository implements ChildRepository {
  FirestoreChildRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _children =>
      _db.collection('children');

  @override
  Stream<List<ChildProfile>> watchChildren(String parentUid) {
    // Lọc theo parentUid: Security Rules chỉ cho phụ huynh đọc con của mình,
    // nên query phải có điều kiện này thì mới được phép chạy.
    return _children
        .where('parentUid', isEqualTo: parentUid)
        // Cần cả thay đổi metadata: khi server xác nhận bản lưu trên máy vẫn
        // đúng thì chỉ metadata đổi, không có dữ liệu mới.
        .snapshots(includeMetadataChanges: true)
        .map(
          (snapshot) =>
              [
                  for (final doc in snapshot.docs)
                    fromDocument(
                      doc.id,
                      doc.data(),
                      fromCache: snapshot.metadata.isFromCache,
                    ),
                ]
                // Sắp ở máy cho khỏi phải tạo composite index trên Firestore.
                ..sort((a, b) => a.name.compareTo(b.name)),
        );
  }

  @override
  Future<ChildProfile> addChild({
    required String parentUid,
    required String name,
    required int birthYear,
    String? avatar,
  }) async {
    final ref = await _children.add({
      'parentUid': parentUid,
      'name': name.trim(),
      'birthYear': birthYear,
      'avatar': ?avatar,
      'paused': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ChildProfile(
      id: ref.id,
      parentUid: parentUid,
      name: name.trim(),
      birthYear: birthYear,
      avatar: avatar,
    );
  }

  @override
  Future<void> setPaused({required String childId, required bool paused}) {
    return _children.doc(childId).update({'paused': paused});
  }

  /// Chuyển document Firestore thành [ChildProfile]; trường sai kiểu thành null.
  static ChildProfile fromDocument(
    String id,
    Map<String, dynamic> data, {
    bool fromCache = false,
  }) {
    final lastSeen = data['lastSeen'];
    final battery = data['batteryLevel'];
    final birthYear = data['birthYear'];
    return ChildProfile(
      id: id,
      parentUid: data['parentUid'] as String? ?? '',
      name: data['name'] as String? ?? '',
      birthYear: birthYear is num ? birthYear.toInt() : 0,
      avatar: data['avatar'] is String ? data['avatar'] as String : null,
      deviceUid: data['deviceUid'] as String?,
      deviceName: data['deviceName'] as String?,
      batteryLevel: battery is num ? battery.toInt() : null,
      lastSeen: lastSeen is Timestamp ? lastSeen.toDate() : null,
      paused: data['paused'] == true,
      fromCache: fromCache,
    );
  }
}
