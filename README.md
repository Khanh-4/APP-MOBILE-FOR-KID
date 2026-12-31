# KidTime: quản lý thời gian dùng thiết bị của trẻ em

Đồ án cuối kỳ môn **CMP177 – Lập trình trên thiết bị di động (Flutter)**.

KidTime là một app Flutter có hai vai trò:

- **Máy phụ huynh** (Android hoặc iPhone): xem con dùng máy bao lâu, đặt giới hạn, duyệt yêu cầu xin thêm giờ.
- **Máy của con** (Android 8.0 trở lên): đếm thời gian dùng từng app, khoá app khi hết giờ, cho con xin thêm giờ và gửi SOS.

Phía con chỉ hỗ trợ Android, vì muốn giới hạn thời gian dùng máy trên iOS (Screen Time API) thì phải được Apple cấp quyền riêng.

## Nhóm

| Thành viên | GitHub | Phụ trách |
|---|---|---|
| Cao Duy Quốc Khánh | [@Khanh-4](https://github.com/Khanh-4) | Máy của con, phần native Android (UsageStats, màn hình khoá) |
| Lê Lương Đại Hợp | [@katosama0902-pixel](https://github.com/katosama0902-pixel) | Tài khoản, liên kết máy, luật, duyệt yêu cầu |
| Nguyễn Bảo Trân | [@shingetsu194](https://github.com/shingetsu194) | Dashboard, thống kê, vị trí, thông báo |

## Trạng thái hiện tại

Các chức năng chính đã có đủ, nhóm đang thử trên máy thật và hoàn thiện. Phía phụ huynh đã dùng Firebase thật (Auth + Firestore): tài khoản, danh sách con, liên kết máy và luật đều lưu trên Firestore. Máy con nhận luật từ Firestore, hiện tên con và số phút còn lại tính từ luật thật và số phút đã dùng, và gửi được yêu cầu xin thêm giờ.

| Phần | Trạng thái |
|---|---|
| Chọn vai trò máy (phụ huynh / con), máy nhớ vai trò cho lần mở sau | Đã làm (đổi lại bằng nút "Đổi vai trò") |
| Dashboard phụ huynh: danh sách con, tạm dừng máy, thêm con | Đã làm, đọc/ghi Firestore. Mỗi con có số phút đã dùng hôm nay, thời gian còn lại, top 5 app, pin và lần online cuối, cập nhật realtime (người làm đã thử trên hai emulator, chưa thử trên máy thật) |
| Màn hình chính của con: thời gian còn lại, app đã dùng, xin thêm giờ, SOS | Đã làm: tên con, giới hạn hôm nay, giờ được duyệt thêm, giới hạn từng app và Tạm dừng lấy từ Firestore; số phút lấy từ máy, cập nhật mỗi 30 giây và khi phụ huynh đổi luật (đã thử trên hai emulator) |
| Đăng ký, đăng nhập, đăng xuất, quên mật khẩu của phụ huynh (email/mật khẩu, Firebase Auth) | Đã làm |
| Thêm hồ sơ con (tên, năm sinh, avatar), liên kết máy con bằng mã QR (hoặc nhập mã 6 ký tự), mã hết hạn sau 10 phút | Đã làm (Firestore, máy con đăng nhập ẩn danh). Đã thử quét QR bằng camera của điện thoại thật ngày 30/12/2026 |
| Đặt luật cho con: giới hạn mỗi ngày theo thứ, giới hạn theo app, chặn app, khung giờ cấm | Đã làm phía phụ huynh, lưu Firestore; máy con nghe luật realtime kể cả khi app đã đóng (đã thử trên hai emulator) |
| Đọc thời gian dùng app thật (UsageStats) trên máy con | Đã làm, xem ở màn debug "[Debug] Xem số phút thật" |
| Service chạy nền đo thời gian, tự bật lại khi khởi động máy | Đã làm. Service tự ghi số phút hôm nay, pin và lần online cuối lên Firestore mỗi phút, kể cả khi app đã đóng; màn hình tắt thì báo online khoảng 10 phút một lần, máy ngủ sâu thì khoảng 20 phút, có lúc gần 30 (có unit test; đã thử trên một máy Xiaomi thật, chạy qua đêm gần 12 giờ không bị dừng, số liệu ở [`docs/01-requirements.md`](docs/01-requirements.md) mục 3; cần bật "Chạy nền" và "Tự khởi động" trong màn cấp quyền: thiếu chúng máy có thể hoãn việc báo online và không tự bật lại giám sát sau khi cập nhật app; khởi động lại máy Xiaomi thì giám sát tự chạy khoảng 30–40 giây sau khi mở khoá, không cần mở app, và khoá luôn app bị chặn đang mở) |
| Cấp quyền từng bước trên máy con (dữ liệu sử dụng, hiển thị trên app khác, thông báo, chạy nền) | Đã làm, kiểm tra lại mỗi lần mở app |
| Khoá app thật khi hết giờ, app bị chặn, giờ cấm, tạm dừng; cảnh báo trước 5 và 1 phút | Đã làm ở máy con. Luật, Tạm dừng và giờ được duyệt thêm đến từ Firestore ngay trong service chạy nền, kể cả khi app máy con đã bị vuốt tắt (ADR-005) |
| App mới cài trên máy con bị khoá tới khi phụ huynh duyệt | Đã làm: service tự gửi yêu cầu lên phụ huynh ngay lúc cài app; phụ huynh Đồng ý thì máy con mở khoá (đã thử trên hai emulator). Chỉ tính app không phải app hệ thống, cài sau lần đầu bật giám sát. Bị từ chối thì con bấm "Xin bố mẹ lại" trên màn khoá (chỉ gửi được khi yêu cầu trước đã có trả lời) |
| Thống kê 7 ngày, theo ứng dụng, so sánh với tuần trước | Đã làm, đọc số liệu 14 ngày gần nhất từ Firestore (người làm đã thử trên hai emulator, chưa thử trên máy thật) |
| Hộp thông báo của phụ huynh | Làm một phần: hiện máy con tắt hoặc bật lại quyền (đọc Firestore, nhớ đã đọc; người làm đã thử trên hai emulator) và máy con mất kết nối quá 45 phút. SOS và vào, ra vùng an toàn cũng hiện ở đây. Chỉ thấy khi mở app, chưa có thông báo đẩy. Chưa có cảnh báo sắp hết giờ và yêu cầu mới |
| PIN khoá cài đặt máy con, mở app phụ huynh bằng vân tay | Đã làm: PIN lưu dạng băm trên Firestore và đồng bộ sang máy con; vân tay chỉ có trên Android và chỉ hỏi khi mở phiên mới (người làm đã thử trên hai emulator). Nhập PIN sai và đúng đã thử trên điện thoại thật; vân tay chưa thử trên máy thật |
| SOS kèm vị trí | Đã làm: máy con gửi lên Firestore, không lấy được vị trí vẫn gửi; mất mạng thì báo cho con và tự gửi khi có mạng lại. Đã thử từ điện thoại thật sang emulator phụ huynh ngày 30/12/2026, cả khi mất mạng |
| Bản đồ vị trí và vùng an toàn | Đã làm: xem vị trí gần nhất trên OpenStreetMap, tạo vùng an toàn, lịch sử vào và ra vùng. Con phải tự bấm chia sẻ và bấm lại sau khi mở lại app. Đã thử chia sẻ vị trí từ điện thoại thật, vẫn chạy khi phụ huynh Tạm dừng rồi mở lại; chưa thử đi qua ranh giới vùng trên máy thật |

Việc tiếp theo của từng người và các giới hạn đã biết nằm trong [`docs/STATUS.md`](docs/STATUS.md). Danh sách 15 chức năng dự kiến và lộ trình nằm trong [`docs/PLAN.md`](docs/PLAN.md).

## Yêu cầu môi trường

- **Flutter 3.47.1** (kênh stable, đi kèm Dart 3.13.1). CI dùng đúng phiên bản này. Bản mới hơn có thể báo cảnh báo khác khi chạy `flutter analyze`.
- **Android Studio** có Android SDK, và một emulator hoặc điện thoại Android 8.0 (API 26) trở lên.
- Chỉ build iOS khi có máy Mac cài Xcode, và chỉ dùng cho vai trò phụ huynh.

Kiểm tra môi trường:

```bash
flutter --version   # phải là 3.47.1
flutter doctor
```

## Cài đặt và chạy

```bash
git clone https://github.com/Khanh-4/APP-MOBILE-FOR-KID.git
cd APP-MOBILE-FOR-KID
flutter pub get
flutter devices          # xem danh sách emulator / máy đang kết nối
flutter run              # hoặc: flutter run -d <device-id>
```

Cũng có thể mở thư mục project bằng Android Studio, chọn thiết bị rồi bấm **Run**.

### Cấu hình Firebase (bắt buộc, làm một lần trên mỗi máy)

App dùng project Firebase `kidtime-7ecbf` (xem [`.env.example`](.env.example)). Cấu hình Firebase **không có trong repo**: mỗi người tự sinh trên máy mình.

1. Nhờ trưởng nhóm thêm email Google của bạn vào project (Firebase Console → Project settings → Users and permissions), rồi chấp nhận lời mời trong email.
2. Cài công cụ (cần Node.js):
   ```bash
   npm install -g firebase-tools
   dart pub global activate flutterfire_cli
   ```
   Trên Windows, thêm `%LOCALAPPDATA%\Pub\Cache\bin` vào PATH để gọi được `flutterfire`.
3. Đăng nhập và sinh cấu hình:
   ```bash
   firebase login
   flutterfire configure --project=kidtime-7ecbf --platforms=android,ios
   ```
   Lệnh này tạo `lib/firebase_options.dart` và `android/app/google-services.json`. **Đừng commit hai file này** (đã có trong `.gitignore`).

Nếu thiếu bước này, `flutter run` sẽ báo không tìm thấy `firebase_options.dart`. CI dùng bản giả ở `tool/ci/firebase_options_stub.dart`.

Khi app mở lên:

- Chọn **"Tôi là phụ huynh"**, rồi đăng ký tài khoản (hoặc đăng nhập) để vào dashboard. Tài khoản lưu thật trên Firebase Auth của project.
- Phụ huynh bấm **Thêm con**, nhập tên và năm sinh, app hiện mã QR. Trên máy con chọn **"Đây là máy của con"**, quét mã (hoặc gõ mã) để liên kết. Xong thì bấm vào tên con trên dashboard để đặt luật.
- Sau khi liên kết, máy con vào màn hình chính: phụ huynh đổi giới hạn hôm nay thì số phút còn lại trên máy con đổi theo. Bấm **Xin thêm giờ** để gửi yêu cầu: máy phụ huynh hiện thông báo và số trên nút chuông, bấm vào để đồng ý hoặc từ chối. Bấm vào một app trong danh sách để xem màn hình khoá.

Project Firebase phải bật hai cách đăng nhập **Email/Password** (phụ huynh) và **Anonymous** (máy con) ở Firebase Console → Authentication → Sign-in method, và phải deploy luật bảo mật trong [`firestore.rules`](firestore.rules):

```bash
firebase deploy --only firestore:rules
```

**Đăng nhập bằng Google** (làm một lần cho project, rồi mỗi máy làm bước 2–3):

1. Firebase Console → Authentication → Sign-in method → bật **Google**.
2. Thêm SHA-1 của khoá debug trên máy bạn vào app Android (Project settings → Your apps → Android → Add fingerprint). Lấy SHA-1 bằng:
   ```bash
   keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
   ```
3. Chạy lại `flutterfire configure --project=kidtime-7ecbf --platforms=android,ios` để tải `google-services.json` mới (có web client ID).

Thiếu một trong các bước này thì nút "Tiếp tục với Google" báo "Đăng nhập Google chưa được cấu hình". Trên iOS cần thêm URL scheme từ `GoogleService-Info.plist`, chưa làm.

> **Dùng WSL trên Windows:** đừng chạy `flutter pub get` trong WSL rồi mở project bằng Android Studio trên Windows. WSL ghi đường dẫn Linux vào `.dart_tool/package_config.json`, khiến Android Studio báo hàng trăm lỗi. Nếu lỡ chạy rồi, chạy lại `flutter pub get` bằng Flutter trên Windows là hết.

## Kiểm tra code

Chạy giống CI trước khi push:

```bash
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Một số lệnh khác:

```bash
flutter test test/features/child/child_home_screen_test.dart   # chạy một file test
flutter test --coverage                                          # ghi ra coverage/lcov.info
```

Unit test Kotlin của rule engine (cần JDK, ví dụ JDK đi kèm Android Studio trong `JAVA_HOME`). Rule engine
Dart và Kotlin chạy chung bộ ca `test/domain/rule_cases.json`, nên `flutter test` và lệnh dưới phải cùng xanh
(CI chạy cả hai; trên CI, `google-services.json` là bản giả `tool/ci/google-services.stub.json`):

```bash
cd android
./gradlew :app:testDebugUnitTest
```

## Công nghệ và cấu trúc

- **Flutter** + **Provider**: dùng duy nhất Provider để quản lý state cho cả app.
- **Repository pattern**: giao diện chỉ phụ thuộc vào interface. `main.dart` dùng bản Firestore (`Firestore…Repository`), test dùng bản giả (`Fake…Repository`) và `fake_cloud_firestore`.
- **Firebase** (Auth, Firestore): đăng nhập email/mật khẩu và ẩn danh (máy con); Firestore lưu hồ sơ con, mã liên kết, luật, thời gian dùng, yêu cầu, sự kiện, vị trí và vùng an toàn.

```
lib/
  core/        # theme, route, widget dùng chung
  data/        # model và repository
  domain/      # logic thuần, ví dụ tính thời gian còn lại (Khánh)
  features/    # mỗi thư mục do một người phụ trách
    auth/  pairing/  rules/  requests/   # Hợp
    child/                                # Khánh
    dashboard/  reports/  location/  settings/  # Trân
  native/      # cầu nối MethodChannel sang Kotlin (Khánh)
test/          # cấu trúc giống lib/
```

## Tài liệu

| Tài liệu | Nội dung |
|---|---|
| [`docs/PLAN.md`](docs/PLAN.md) | Kế hoạch tổng: chức năng, phân công, lộ trình, kịch bản demo |
| [`docs/01-requirements.md`](docs/01-requirements.md) | Yêu cầu chức năng và phi chức năng |
| [`docs/02-architecture.md`](docs/02-architecture.md) | Kiến trúc, phân chia module |
| [`docs/03-tech-stack.md`](docs/03-tech-stack.md) | Thư viện, quyền Android |
| [`docs/04-data-model.md`](docs/04-data-model.md) | Cấu trúc Firestore, Security Rules |
| [`docs/05-native-bridge.md`](docs/05-native-bridge.md) | Giao tiếp Kotlin ↔ Dart (MethodChannel) |
| [`docs/06-screens.md`](docs/06-screens.md) | Danh sách màn hình |
| [`docs/decisions.md`](docs/decisions.md) | Các quyết định kỹ thuật (ADR) |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Quy trình Git, cách đặt tên nhánh và commit |

## Bảo mật

Repo này để public, nên **không commit** API key, `google-services.json`, `GoogleService-Info.plist`, `lib/firebase_options.dart` hay token. Cách tự sinh các file này: mục [Cấu hình Firebase](#cấu-hình-firebase-bắt-buộc-làm-một-lần-trên-mỗi-máy); mẫu biến môi trường: [`.env.example`](.env.example).
