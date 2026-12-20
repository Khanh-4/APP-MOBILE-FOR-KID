import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/local/device_store.dart';
import 'data/repositories/firebase_auth_repository.dart';
import 'data/repositories/firestore_child_device_repository.dart';
import 'data/repositories/firestore_child_repository.dart';
import 'data/repositories/firestore_pairing_repository.dart';
import 'data/repositories/firestore_request_repository.dart';
import 'data/repositories/firestore_rules_repository.dart';
// Sinh bằng `flutterfire configure`, không có trong repo (xem README).
import 'firebase_options.dart';
import 'native/fake_native_bridge.dart';
import 'native/method_channel_native_bridge.dart';
import 'native/native_bridge.dart';

Future<void> main() async {
  // Firebase gọi vào code native nên phải có binding trước runApp.
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // UsageStats chỉ có trên Android; iOS (chỉ dùng vai trò phụ huynh) và
  // desktop dùng bản giả để app vẫn chạy được.
  final NativeBridge nativeBridge =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? MethodChannelNativeBridge()
      : FakeNativeBridge();

  // FR-02: đọc vai trò đã lưu để mở thẳng màn phụ huynh hoặc màn của con.
  final deviceStore = SharedPrefsDeviceStore();
  final initialRole = await startupRole(deviceStore);

  // Repository thật (Firebase Auth + Firestore) chỉ chọn tại đây; test dùng
  // các bản Fake* với cùng interface.
  runApp(
    KidTimeApp(
      authRepository: FirebaseAuthRepository(),
      childRepository: FirestoreChildRepository(),
      pairingRepository: FirestorePairingRepository(),
      rulesRepository: FirestoreRulesRepository(),
      requestRepository: FirestoreRequestRepository(),
      childDeviceRepository: FirestoreChildDeviceRepository(),
      deviceStore: deviceStore,
      nativeBridge: nativeBridge,
      initialRole: initialRole,
    ),
  );
}
