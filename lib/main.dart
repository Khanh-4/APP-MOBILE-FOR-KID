import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'data/repositories/fake_child_repository.dart';
import 'native/fake_native_bridge.dart';
import 'native/method_channel_native_bridge.dart';
import 'native/native_bridge.dart';

void main() {
  // UsageStats chỉ có trên Android; iOS (chỉ dùng vai trò phụ huynh) và
  // desktop dùng bản giả để app vẫn chạy được.
  final NativeBridge nativeBridge =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? MethodChannelNativeBridge()
      : FakeNativeBridge();

  // Chưa nối Firebase: dùng dữ liệu giả. Khi có Firestore, thay bằng
  // repository thật tại đây (và chỉ tại đây).
  runApp(
    KidTimeApp(
      childRepository: FakeChildRepository(),
      nativeBridge: nativeBridge,
    ),
  );
}
