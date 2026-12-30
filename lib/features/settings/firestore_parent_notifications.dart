import 'package:cloud_firestore/cloud_firestore.dart';

import '../location/child_location_provider.dart';
import 'parent_notifications.dart';

class FirestoreParentNotifications {
  FirestoreParentNotifications([FirebaseFirestore? firestore])
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Stream<List<ParentNotice>> watchChild(String childId, String childName) {
    return _firestore
        .collection('children')
        .doc(childId)
        .collection('events')
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs) ?_noticeFrom(doc, childName),
          ],
        );
  }

  Future<void> markSeen(List<String> paths) async {
    await Future.wait([
      for (final path in paths) _firestore.doc(path).update({'seen': true}),
    ]);
  }

  ParentNotice? _noticeFrom(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    String childName,
  ) {
    final data = doc.data();
    final createdAt = data['at'] is Timestamp ? data['at'] : data['createdAt'];
    if (createdAt is! Timestamp) return null;

    final missing = data['missing'];
    final permissions = [
      if (missing is List && missing.contains('usage'))
        'quyền truy cập sử dụng',
      if (missing is List && missing.contains('overlay')) 'quyền hiển thị đè',
    ];
    final permissionLabel = permissions.isEmpty
        ? 'quyền KidTime cần'
        : permissions.join(' và ');
    final (type, message) = switch (data['type']) {
      'permission_lost' => (
        ParentNoticeType.permissionLost,
        'Máy của $childName đã tắt $permissionLabel.',
      ),
      'permission_restored' => (
        ParentNoticeType.permissionRestored,
        'Máy của $childName đã bật lại $permissionLabel.',
      ),
      'sos' => (ParentNoticeType.sos, '$childName đã gửi SOS.'),
      'geofence_enter' => (
        ParentNoticeType.zoneEntered,
        '$childName đã vào vùng an toàn.',
      ),
      'geofence_exit' => (
        ParentNoticeType.zoneExited,
        '$childName đã rời vùng an toàn.',
      ),
      'offline' => (
        ParentNoticeType.offline,
        'Máy của $childName đã mất kết nối.',
      ),
      _ => (null, ''),
    };
    if (type == null) return null;
    final sentAt = createdAt.toDate();
    final position = type == ParentNoticeType.sos ? _readPosition(data) : null;
    final sos = type == ParentNoticeType.sos
        ? SosAlert(sentAt: sentAt, position: position)
        : null;
    return ParentNotice(
      id: doc.reference.path,
      type: type,
      message: sos == null
          ? message
          : position == null
          ? '$message Chưa có vị trí kèm theo.'
          : '$message\nVị trí khi gửi: ${position.coordinates}',
      createdAt: sentAt,
      isRead: data['seen'] == true,
      sosAlert: sos,
    );
  }

  ChildPosition? _readPosition(Map<String, dynamic> data) {
    final lat = data['lat'];
    final lng = data['lng'];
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
}
