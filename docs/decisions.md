# Ghi nhận quyết định (Architecture Decision Records)

> Mỗi quyết định: bối cảnh → quyết định → lý do → hệ quả. Thêm mục mới ở cuối, không sửa mục cũ (đổi ý thì ghi ADR mới "thay thế ADR-xxx"). Đây cũng là tài liệu ôn vấn đáp.

## ADR-001: Máy trẻ em chỉ hỗ trợ Android
- **Trạng thái:** Đề xuất
- **Bối cảnh:** Giám sát và khóa app cần API hệ thống. iOS chỉ cho làm qua Screen Time API (FamilyControls), bắt buộc Apple duyệt entitlement.
- **Quyết định:** Vai trò Trẻ em chỉ chạy trên Android 8.0+. Vai trò Phụ huynh chạy cả Android và iOS.
- **Lý do:** Android có `UsageStatsManager` và overlay, không cần ai duyệt; vừa sức trong 5 tuần.
- **Hệ quả:** Cần ít nhất 1 điện thoại Android thật. iOS ghi vào "Hướng phát triển".

## ADR-002: Firebase (Auth + Firestore), không tự viết backend
- **Trạng thái:** Đề xuất
- **Bối cảnh:** Cần đồng bộ realtime giữa máy PH và máy con; nhóm 3 người, thời gian ngắn.
- **Quyết định:** Firebase Auth + Cloud Firestore, gói Spark (miễn phí).
- **Lý do:** Bài 6 có app mẫu Chat dùng Firestore + Auth; `snapshots()` cho realtime sẵn; không vận hành server.
- **Hệ quả:** Phân quyền bằng Security Rules (NFR-06); dữ liệu thiết kế kiểu NoSQL.

## ADR-003: Thông báo cục bộ thay cho FCM
- **Trạng thái:** Đề xuất, **[CẦN CHỐT]** nếu nhóm gắn được gói Blaze
- **Bối cảnh:** Push từ server cần Cloud Functions, mà Cloud Functions yêu cầu gói Blaze (gắn thẻ thanh toán).
- **Quyết định:** App PH lắng nghe Firestore (requests, events) và tự hiện `flutter_local_notifications`.
- **Hệ quả:** App PH bị tắt hẳn thì không nhận thông báo. FCM là phần mở rộng.

## ADR-004: Provider là thư viện quản lý trạng thái duy nhất
- **Trạng thái:** Đề xuất
- **Bối cảnh:** Bài 7 dạy Provider, BLoC, GetX; vấn đáp thường hỏi phần này.
- **Quyết định:** `provider` + `ChangeNotifier` cho toàn app.
- **Lý do:** Đơn giản nhất, cả 3 người giải thích được.
- **Hệ quả:** Không trộn BLoC/GetX. Logic nghiệp vụ đặt ở rule engine Dart thuần.

## ADR-005: Giám sát và khóa chạy trong Foreground Service Kotlin
- **Trạng thái:** Đề xuất, xác nhận sau spike tuần 1
- **Bối cảnh:** Flutter không chạy liên tục khi app đóng; không có API Dart cho UsageStats/overlay.
- **Quyết định:** Foreground Service Kotlin, giao tiếp qua `MethodChannel`/`EventChannel` (`05-native-bridge.md`).
- **Hệ quả:** Có code Kotlin trong repo; cần chốt service tự nghe Firestore hay giữ Flutter engine chạy nền.
- **Chốt (12/2026):** không giữ Flutter engine chạy nền.
  - **Ghi** (usage, pin, lần online cuối): service Kotlin tự ghi bằng Firebase SDK native (`FirestoreSync`), nên vẫn chạy khi app đã đóng. Kotlin dùng chung phiên đăng nhập ẩn danh mà FlutterFire tạo, vì cả hai dùng cùng một SDK native trong process.
  - **Đọc luật:** service Kotlin tự nghe `children/{id}` (cờ `paused`) và `rules/current` (`FirestoreRules`), lưu vào `MonitorPrefs` như `updateRules`. Tạm dừng, đổi luật và giờ được duyệt thêm tới máy con cả khi app đã bị vuốt tắt (đã thử trên emulator). `ChildSync` bên Dart vẫn nghe khi app mở, để trang chính tính số phút còn lại bằng đúng bộ luật đó; hai bên ghi cùng một Map nên ghi trùng không sao.
