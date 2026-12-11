import 'package:flutter/material.dart';

import 'app.dart';
import 'data/repositories/fake_child_repository.dart';

void main() {
  // Chưa nối Firebase: dùng dữ liệu giả. Khi có Firestore, thay bằng
  // repository thật tại đây (và chỉ tại đây).
  runApp(KidTimeApp(childRepository: FakeChildRepository()));
}
