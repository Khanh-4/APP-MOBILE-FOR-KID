import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'child_device_repository.dart';

/// [ChildDeviceRepository] trên Firestore. Rules cho phép máy con
/// (`children.deviceUid == uid`) đọc `children/{id}` và `rules/current`.
class FirestoreChildDeviceRepository implements ChildDeviceRepository {
  FirestoreChildDeviceRepository({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  @override
  Stream<Map<String, Object?>> watchDeviceRules(String childId) {
    final child = _db.collection('children').doc(childId);
    final rules = child.collection('rules').doc('current');

    // Gộp kiểu combineLatest: chỉ phát khi CẢ HAI document đã về ít nhất một
    // lần. Phát sớm với một nửa dữ liệu sẽ gửi "không có luật" xuống native
    // và mở khoá máy trong chốc lát.
    late final StreamController<Map<String, Object?>> out;
    StreamSubscription<Object?>? childSub;
    StreamSubscription<Object?>? rulesSub;
    bool? paused;
    Map<String, Object?>? rulesDoc;
    var rulesLoaded = false;

    void emit() {
      final p = paused;
      if (p == null || !rulesLoaded) return;
      out.add(deviceRulesFrom(rulesDoc, paused: p));
    }

    out = StreamController<Map<String, Object?>>(
      onListen: () {
        childSub = child.snapshots().listen((snap) {
          // Hồ sơ con không có (bị xoá, hoặc cache trống lúc mất mạng): không
          // biết có đang Tạm dừng không, nên không phát gì, native giữ luật cũ.
          if (!snap.exists) return;
          paused = snap.data()?['paused'] == true;
          emit();
        }, onError: out.addError);
        rulesSub = rules.snapshots().listen((snap) {
          // "Chưa đặt luật" chỉ tin khi server xác nhận: cache trống cũng trả
          // về exists == false, phát nó sẽ xoá luật trên máy (mở khoá).
          if (!snap.exists && snap.metadata.isFromCache) return;
          rulesDoc = snap.data();
          rulesLoaded = true;
          emit();
        }, onError: out.addError);
      },
      onCancel: () async {
        await childSub?.cancel();
        await rulesSub?.cancel();
      },
    );
    return out.stream;
  }

  @override
  Stream<ChildProfile> watchProfile(String childId) {
    final child = _db.collection('children').doc(childId);
    final rules = child.collection('rules').doc('current');

    // Cùng hai document với watchDeviceRules; SDK dùng chung một listener
    // cho cùng document nên không tốn thêm lượt đọc. Tên app chưa về thì vẫn
    // phát với tên con, trang chính tự dùng package name thay.
    late final StreamController<ChildProfile> out;
    StreamSubscription<Object?>? childSub;
    StreamSubscription<Object?>? rulesSub;
    String? name;
    var appNames = const <String, String>{};

    void emit() {
      final n = name;
      if (n != null) out.add(ChildProfile(name: n, appNames: appNames));
    }

    out = StreamController<ChildProfile>(
      onListen: () {
        childSub = child.snapshots().listen((snap) {
          final value = snap.data()?['name'];
          name = value is String ? value : '';
          emit();
        }, onError: out.addError);
        rulesSub = rules.snapshots().listen((snap) {
          final raw = snap.data()?['appNames'];
          appNames = {
            if (raw is Map)
              for (final MapEntry(:key, :value) in raw.entries)
                if (key is String && value is String) key: value,
          };
          emit();
        }, onError: out.addError);
      },
      onCancel: () async {
        await childSub?.cancel();
        await rulesSub?.cancel();
      },
    );
    return out.stream;
  }
}
