import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/child_request.dart';
import 'request_repository.dart';

/// [RequestRepository] trên Firestore: `children/{childId}/requests/{id}`,
/// kết quả duyệt ghi vào `children/{childId}/rules/current`.
class FirestoreRequestRepository implements RequestRepository {
  FirestoreRequestRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _child(String childId) =>
      _db.collection('children').doc(childId);

  CollectionReference<Map<String, dynamic>> _requests(String childId) =>
      _child(childId).collection('requests');

  @override
  Stream<List<ChildRequest>> watchPending(String childId) {
    // Chỉ lọc một trường nên không cần tạo composite index; sắp xếp ở máy.
    return _requests(childId)
        .where('status', isEqualTo: RequestStatus.pending.value)
        .snapshots()
        .map((snapshot) {
          final list = [
            for (final doc in snapshot.docs) ?fromDocument(childId, doc),
          ];
          list.sort(compareNewestFirst);
          return list;
        });
  }

  @override
  Future<void> sendExtraTime({
    required String childId,
    required int minutes,
    required String reason,
  }) {
    final request = ChildRequest(
      id: '',
      childId: childId,
      type: RequestType.extraTime,
      minutes: minutes,
      reason: reason,
    );
    return _send(childId, request);
  }

  @override
  Future<void> sendNewApp({
    required String childId,
    required String packageName,
    String? appName,
  }) {
    final request = ChildRequest(
      id: '',
      childId: childId,
      type: RequestType.newApp,
      packageName: packageName,
      appName: appName,
    );
    return _send(childId, request);
  }

  Future<void> _send(String childId, ChildRequest request) {
    return _requests(childId)
        .add({...request.toMap(), 'createdAt': FieldValue.serverTimestamp()});
  }

  @override
  Future<void> approve(ChildRequest request, {DateTime? now}) {
    final requestRef = _requests(request.childId).doc(request.id);
    final rulesRef = _child(request.childId).collection('rules').doc('current');
    final day = ChildRequest.dayKey(now ?? DateTime.now());

    // Transaction: đọc trạng thái yêu cầu và luật hiện tại rồi ghi cả hai cùng
    // lúc, nên hai người duyệt cùng lúc không cộng giờ hai lần.
    return _db.runTransaction((tx) async {
      final snapshot = await tx.get(requestRef);
      final current = snapshot.exists
          ? fromDocument(request.childId, snapshot)
          : null;
      if (current == null || !current.isPending) {
        throw RequestAlreadyHandled(request.id);
      }
      final rules = (await tx.get(rulesRef)).data() ?? const {};

      final Map<String, Object?> change = switch (current.type) {
        RequestType.extraTime => {
          'bonus': {
            'date': day,
            'minutes': _bonusToday(rules, day) + (current.minutes ?? 0),
          },
        },
        RequestType.newApp => {
          'approvedApps': {
            ..._approvedApps(rules),
            current.packageName!,
          }.toList()..sort(),
        },
      };
      // Ghi lại cả document (đã đọc trong transaction) thay vì merge, giống
      // FirestoreRulesRepository.saveRules: các trường luật khác giữ nguyên.
      tx.set(rulesRef, {
        ...rules,
        ...change,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.update(requestRef, {
        'status': RequestStatus.approved.value,
        'resolvedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> deny(ChildRequest request) {
    final requestRef = _requests(request.childId).doc(request.id);
    return _db.runTransaction((tx) async {
      final snapshot = await tx.get(requestRef);
      final current = snapshot.exists
          ? fromDocument(request.childId, snapshot)
          : null;
      if (current == null || !current.isPending) {
        throw RequestAlreadyHandled(request.id);
      }
      tx.update(requestRef, {
        'status': RequestStatus.denied.value,
        'resolvedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Số phút đã được cộng hôm nay (bonus của ngày khác thì bỏ).
  static int _bonusToday(Map<String, dynamic> rules, String day) {
    final bonus = rules['bonus'];
    if (bonus is! Map || bonus['date'] != day) return 0;
    final minutes = bonus['minutes'];
    return minutes is num ? minutes.toInt() : 0;
  }

  static Set<String> _approvedApps(Map<String, dynamic> rules) {
    final raw = rules['approvedApps'];
    return raw is List ? raw.whereType<String>().toSet() : <String>{};
  }

  static ChildRequest? fromDocument(
    String childId,
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data == null) return null;
    return ChildRequest.fromMap(
      doc.id,
      childId,
      data,
      createdAt: _date(data['createdAt']),
      resolvedAt: _date(data['resolvedAt']),
    );
  }

  static DateTime? _date(Object? raw) => raw is Timestamp ? raw.toDate() : null;
}
