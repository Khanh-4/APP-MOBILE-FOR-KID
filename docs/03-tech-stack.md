# 03 – Công nghệ và quyền Android (Tech stack & Permissions)

> Bản nháp. Phiên bản thư viện chốt khi tạo project (`flutter pub add` lấy bản mới nhất), sau đó ghi lại ở đây.

## 1. Tech stack

| Thành phần | Công nghệ | Mục đích | Bám bài |
|---|---|---|---|
| Ngôn ngữ / framework | Dart 3, Flutter (stable) | Toàn bộ UI và logic | Bài 2–4 |
| Native Android | Kotlin, Foreground Service, `UsageStatsManager`, `WindowManager` overlay | Đo thời gian dùng app, khóa app | — |
| Cầu nối native | `MethodChannel`, `EventChannel` | Flutter ↔ Kotlin | — |
| Xác thực | `firebase_auth` (email, Google cho PH; ẩn danh cho máy con) | Đăng nhập | Bài 6 P2 |
| CSDL + realtime | `cloud_firestore` | Lưu trữ, đồng bộ realtime 2 máy | Bài 6 P2 |
| State management | `provider` | Quản lý trạng thái thống nhất | Bài 7 |
| Lưu cục bộ | `shared_preferences` (vai trò máy, cài đặt), `sqflite` (cache usage khi offline) | Offline | Bài 6 P1 |
| Điều hướng | `go_router` hoặc `Navigator` + named routes **[CẦN CHỐT]** | Chuyển màn hình | Bài 3 |
| QR | `qr_flutter`, `mobile_scanner` | Liên kết máy | Chủ đề 10 |
| Biểu đồ | `fl_chart` | Thống kê | — |
| Bản đồ / vị trí | `flutter_map` (OpenStreetMap), `latlong2`, `geolocator` | Vị trí, vùng an toàn | Chủ đề 9 |
| Thông báo | `flutter_local_notifications` | Thông báo cho PH | Chủ đề 7 |
| Quyền | `permission_handler` (+ intent native cho Usage Access, overlay) | Xin quyền | Chủ đề 7 |
| Bảo mật | `local_auth` (vân tay), PIN băm lưu Firestore | Khóa cài đặt | Chủ đề 11 |
| Hiệu ứng | `shimmer`, `flutter_animate` | Loading, chuyển cảnh | Chủ đề 1 |
| Thông tin thiết bị | `device_info_plus`, `battery_plus` | Tên máy, pin cho dashboard | Chủ đề 5 |
| Lint | `flutter_lints` | Quy tắc code | — |
| Test | `flutter_test`, `mocktail`, `fake_cloud_firestore` | Unit/widget test | — |
| CI | GitHub Actions | analyze + test mỗi PR | — |
| Quay demo | `scrcpy` | Chiếu màn hình 2 máy | — |

Không dùng: Cloud Functions/FCM (cần gói Blaze, xem ADR-003), Google Maps (cần API key và thẻ thanh toán).

## 2. Quyền Android trên máy con

| Quyền | Để làm gì | Cách xin | FR |
|---|---|---|---|
| `PACKAGE_USAGE_STATS` (Usage Access) | Đọc thời gian dùng từng app | Mở `Settings.ACTION_USAGE_ACCESS_SETTINGS`, người dùng bật tay | FR-05 |
| `SYSTEM_ALERT_WINDOW` (hiển thị trên app khác) | Vẽ màn hình khóa đè lên app bị chặn | `Settings.ACTION_MANAGE_OVERLAY_PERMISSION` | FR-09 |
| `FOREGROUND_SERVICE` (+ loại phù hợp trên Android 14) | Service chạy liên tục | Khai báo manifest | FR-05, FR-09 |
| `POST_NOTIFICATIONS` (Android 13+) | Thông báo bắt buộc của foreground service | Hộp thoại runtime | FR-05 |
| `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Tránh bị hệ thống dừng service | Intent hệ thống | NFR-03 |
| `RECEIVE_BOOT_COMPLETED` | Tự chạy lại service khi khởi động máy | Khai báo manifest | NFR-03 |
| `ACCESS_FINE_LOCATION`, `ACCESS_BACKGROUND_LOCATION` | Vị trí, vùng an toàn, SOS | Runtime, bước 2 chọn "Luôn cho phép" | FR-13, FR-14 |
| `QUERY_ALL_PACKAGES` | Liệt kê app đã cài (tên, icon) | Khai báo manifest (chấp nhận được vì không lên Play Store) | FR-07, FR-12 |
| `CAMERA` | Quét QR | Runtime | FR-03 |
| `INTERNET` | Firestore | Manifest | — |

Máy phụ huynh chỉ cần `INTERNET`, `POST_NOTIFICATIONS` và vân tay qua `local_auth`.

**Minh bạch với trẻ (NFR-08):** máy con luôn có thông báo cố định "Thiết bị đang được phụ huynh quản lý". App không đọc nội dung màn hình, tin nhắn hay lịch sử web.
