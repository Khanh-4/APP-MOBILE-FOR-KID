# 05 – Hợp đồng Flutter ↔ Kotlin (Native bridge)

> Bản nháp. Người phụ trách: Khánh. Chốt sớm để Hợp và Trân dùng bản giả (fake) trong lúc phần native chưa xong.

## Kênh

| Kênh | Loại | Tên |
|---|---|---|
| Lệnh | `MethodChannel` | `kidtime/control` |
| Sự kiện từ native | `EventChannel` | `kidtime/events` |

## Phương thức (`kidtime/control`)

| Method | Tham số | Trả về | Mô tả |
|---|---|---|---|
| `getPermissionStatus` | — | `{usage, overlay, notifications, batteryIgnored: bool, location: "none"/"foreground"/"always", autostart: bool?}` | FR-04. `autostart`: quyền "Tự khởi động" của Xiaomi, `null` nếu máy không có |
| `openPermissionSettings` | `{type: "usage"/"overlay"/"notifications"/"battery"/"autostart"}` | `void` | Mở trang cài đặt tương ứng; `battery` hiện hộp thoại "cho phép chạy nền" |
| `requestNotificationPermission` | — | `bool` | Android 13+: hộp thoại xin `POST_NOTIFICATIONS`; `false` nếu bị từ chối (khi đó mở `openPermissionSettings` loại `notifications`) |
| `getInstalledApps` | — | `[{packageName, appName, iconBase64, isSystem}]` | FR-07, FR-12 |
| `getUsageToday` | — | `{totalMin, apps: {pkg: min}}` | FR-05 |
| `getUsageRange` | `{from, to}` (`yyyy-MM-dd`) | `{date: {totalMin, apps}}` | Đồng bộ bù khi offline |
| `startMonitoring` | `{childId}` | `void` | Bật foreground service |
| `stopMonitoring` | `{pin}` | `bool` | Chỉ dừng khi PIN đúng. Chưa đặt PIN: chỉ bản debug được dừng |
| `getMonitoringStatus` | — | `{enabled, running: bool, childId, lastTotalMin: int, lastTickAt: epoch ms, permissionLostAt: epoch ms}` | Trạng thái service; `lastTickAt` dùng làm `lastSeen`; `permissionLostAt` > 0 khi ĐANG thiếu Usage Access/overlay, 0 khi đủ quyền; `permissionIncidents: [{lostAt, restoredAt (0 = chưa có lại), missing: ["usage"/"overlay"]}]` là nhật ký chưa báo phụ huynh, không xoá khi con bật lại quyền (service tự gửi lên `children/{id}/events` rồi mới xoá, xem `PermissionEvents.kt`), tối đa 50 lần |
| `updateRules` | JSON như `rules/current` (`04-data-model.md`) + `paused` | `void` | Service cache luật và áp dụng ngay |

## Sự kiện (`kidtime/events`)

```json
{"type": "lock_shown", "reason": "daily_limit|app_limit|blocked|schedule|paused|new_app", "packageName": "..."}
{"type": "extra_time_requested", "minutes": 15, "reason": "Con làm bài tập"}
{"type": "warning", "minutesLeft": 5, "packageName": "..."}
{"type": "app_installed", "packageName": "...", "appName": "..."}
{"type": "usage_tick", "totalMin": 87}
```

- **Đã có:** `lock_shown` (phát khi vừa chuyển sang khoá hoặc đổi lý do, không phát mỗi tick) và `warning`
  (phát cùng thông báo "còn N phút"). Kotlin: `NativeEvents.kt`; Dart: `NativeBridge.events` → `LockShownEvent`, `WarningEvent`.
  Các loại còn lại chưa phát; phía Dart bỏ qua loại chưa biết.
- Sự kiện chỉ đến khi Flutter đang nghe. App đóng thì sự kiện bị bỏ, nên thứ cần lưu để báo phụ huynh
  (ví dụ `permissionIncidents`) đi qua prefs/Firestore, không qua kênh này.

## Quy tắc

- Dữ liệu qua kênh chỉ là `Map`/`List` JSON đơn giản.
- Rule engine Dart (`lib/domain/rule_engine.dart`) và Kotlin (`RuleEngine.kt`) phải cho cùng kết quả: cả hai chạy chung bộ ca
  `test/domain/rule_cases.json` (Dart: `test/domain/rule_engine_test.dart`; Kotlin: `RuleCasesTest.kt`, Gradle truyền đường dẫn file).
  Đổi luật thì thêm ca vào file JSON trước, rồi sửa cả hai bản. Quy ước đã chốt trong code:
  - `schedules[].days`: ISO, 1 = thứ Hai … 7 = Chủ nhật, là ngày khung giờ **bắt đầu**; `end < start` là khung qua đêm.
  - Thứ tự lý do khoá: `paused` > `schedule` > `blocked` > `new_app` > `app_limit` > `daily_limit`.
  - `new_app` (FR-12): app trong `newApps` (máy con tự biết, không nằm trong luật) mà chưa có trong `approvedApps`.
    Kotlin `NewApps.kt`: app không phải app hệ thống, không có trong danh sách tên gói `known_apps` chụp lúc service chạy lần đầu
    (không so `firstInstallTime`, vì con chỉnh lùi giờ máy là lách được); gỡ hẳn app thì tên bị bỏ khỏi danh sách
    (`PACKAGE_REMOVED` không kèm `EXTRA_REPLACING`, và lọc lại mỗi lần service khởi động), nên cài lại phải xin duyệt lại;
    service tự tạo `children/{id}/requests/new_app_<gói>_<firstInstallTime>` loại `new_app` khi nhận `PACKAGE_ADDED` hoặc khi vừa khoá,
    mỗi lần cài một yêu cầu (ID cố định nên SDK gửi lại khi mất xác nhận cũng không tạo bản trùng).
    Bị từ chối thì màn khoá có nút "Xin bố mẹ lại": service đọc các yêu cầu `new_app` của gói đó và chỉ tạo
    `..._r<số yêu cầu đã có>` khi không còn yêu cầu nào `pending`.
  - `bonus` chỉ tính khi `bonus.date` là hôm nay, và cộng vào cả giới hạn ngày lẫn giới hạn app.
  - Trường sai kiểu bị bỏ qua từng trường (khung giờ sai định dạng bị bỏ cả khung); các luật còn lại vẫn áp dụng.
  - Không bao giờ khoá: KidTime, thanh hệ thống, launcher và app gọi điện mặc định **chỉ khi là app hệ thống**.
- Phía Dart bọc kênh trong interface `NativeBridge` + `FakeNativeBridge` cho test, emulator và iOS.
