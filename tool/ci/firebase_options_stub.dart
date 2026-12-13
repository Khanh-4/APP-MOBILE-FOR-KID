// Bản giả của lib/firebase_options.dart, CHỈ dùng cho CI.
//
// File thật do `flutterfire configure` sinh ra trên máy từng người và nằm
// trong .gitignore (repo public, không commit cấu hình Firebase). CI chỉ chạy
// analyze và test, không kết nối Firebase, nên chép file này vào lib/ là đủ
// để code biên dịch. Xem README, mục "Cấu hình Firebase".
// ignore_for_file: type=lint

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => const FirebaseOptions(
    apiKey: 'ci-stub',
    appId: 'ci-stub',
    messagingSenderId: 'ci-stub',
    projectId: 'ci-stub',
  );
}
