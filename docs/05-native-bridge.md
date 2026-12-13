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
| `getPermissionStatus` | — | `{usage, overlay, notifications, batteryIgnored: bool, location: "none"/"foreground"/"always"}` | FR-04 |
| `openPermissionSettings` | `{type: "usage"/"overlay"/"notifications"/"battery"}` | `void` | Mở trang cài đặt tương ứng; `battery` hiện hộp thoại "cho phép chạy nền" |
| `requestNotificationPermission` | — | `bool` | Android 13+: hộp thoại xin `POST_NOTIFICATIONS`; `false` nếu bị từ chối (khi đó mở `openPermissionSettings` loại `notifications`) |
| `getInstalledApps` | — | `[{packageName, appName, iconBase64, isSystem}]` | FR-07, FR-12 |
| `getUsageToday` | — | `{totalMin, apps: {pkg: min}}` | FR-05 |
| `getUsageRange` | `{from, to}` (`yyyy-MM-dd`) | `{date: {totalMin, apps}}` | Đồng bộ bù khi offline |
| `startMonitoring` | `{childId}` | `void` | Bật foreground service |
| `stopMonitoring` | `{pin}` | `bool` | Chỉ dừng khi PIN đúng. Chưa đặt PIN: chỉ bản debug được dừng |
| `getMonitoringStatus` | — | `{enabled, running: bool, childId, lastTotalMin: int, lastTickAt: epoch ms, permissionLostAt: epoch ms}` | Trạng thái service; `lastTickAt` dùng làm `lastSeen`; `permissionLostAt` > 0 khi ĐANG thiếu Usage Access/overlay, 0 khi đủ quyền; `permissionIncidents: [{lostAt, restoredAt (0 = chưa có lại), missing: ["usage"/"overlay"]}]` là nhật ký chưa báo phụ huynh, không xoá khi con bật lại quyền (chỉ đồng bộ Firestore xoá sau khi gửi xong), tối đa 50 lần |
| `updateRules` | JSON như `rules/current` (`04-data-model.md`) + `paused` | `void` | Service cache luật và áp dụng ngay |

## Sự kiện (`kidtime/events`)

```json
{"type": "lock_shown", "reason": "daily_limit|app_limit|blocked|schedule|paused|new_app", "packageName": "..."}
{"type": "extra_time_requested", "minutes": 15, "reason": "Con làm bài tập"}
{"type": "warning", "minutesLeft": 5}
{"type": "app_installed", "packageName": "...", "appName": "..."}
{"type": "usage_tick", "totalMin": 87}
```

## Quy tắc

- Dữ liệu qua kênh chỉ là `Map`/`List` JSON đơn giản.
- Rule engine Dart (`lib/domain/`) và Kotlin phải cho cùng kết quả: dùng chung bộ test case `test/domain/rule_cases.json`.
  Bản Kotlin đã có: `RuleEngine.kt`, test ở `android/app/src/test/.../RuleEngineTest.kt`. Quy ước đã chốt trong code:
  - `schedules[].days`: ISO, 1 = thứ Hai … 7 = Chủ nhật, là ngày khung giờ **bắt đầu**; `end < start` là khung qua đêm.
  - Thứ tự lý do khoá: `paused` > `schedule` > `blocked` > `app_limit` > `daily_limit`.
  - `bonus` chỉ tính khi `bonus.date` là hôm nay, và cộng vào cả giới hạn ngày lẫn giới hạn app.
  - Không bao giờ khoá: KidTime, mọi launcher, thanh hệ thống, app gọi điện mặc định.
- Phía Dart bọc kênh trong interface `NativeBridge` + `FakeNativeBridge` cho test, emulator và iOS.
