import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/repositories/fake_child_repository.dart';
import 'data/repositories/firebase_auth_repository.dart';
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

  // Đăng nhập dùng Firebase Auth thật. Danh sách con vẫn là dữ liệu giả cho
  // tới khi có Firestore: thay bằng repository thật tại đây (và chỉ tại đây).
  runApp(
    KidTimeApp(
      authRepository: FirebaseAuthRepository(),
      childRepository: FakeChildRepository(),
      nativeBridge: nativeBridge,
    ),
  );
}
