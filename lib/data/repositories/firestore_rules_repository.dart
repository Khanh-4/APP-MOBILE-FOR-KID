import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/child_rules.dart';
import 'rules_repository.dart';

/// [RulesRepository] trên Firestore: document `children/{childId}/rules/current`.
class FirestoreRulesRepository implements RulesRepository {
  FirestoreRulesRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String childId) => _db
      .collection('children')
      .doc(childId)
      .collection('rules')
      .doc('current');

  @override
  Stream<ChildRules> watchRules(String childId) {
    return _doc(childId).snapshots().map((s) => ChildRules.fromMap(s.data()));
  }

  @override
  Future<void> saveRules(String childId, ChildRules rules) {
    final ref = _doc(childId);
    // Đọc bản hiện tại rồi ghi lại cả document: các trường luật được thay hẳn
    // (nên xóa được app đã bỏ giới hạn), còn `bonus`, `approvedApps` do luồng
    // duyệt yêu cầu ghi thì giữ nguyên. Transaction: nếu có người ghi chen
    // giữa lúc đọc và ghi, Firestore tự chạy lại nên không mất dữ liệu.
    return _db.runTransaction((tx) async {
      final current = (await tx.get(ref)).data() ?? const {};
      tx.set(ref, {
        ...current,
        ...rules.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
