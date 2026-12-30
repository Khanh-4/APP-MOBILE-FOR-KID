# 04 – Dữ liệu và Security Rules (Data model)

> Bản nháp. Người phụ trách: Hợp. Thời gian lưu dạng Firestore `Timestamp`; khóa ngày dạng `yyyy-MM-dd` theo giờ máy con.

## 1. Collections

```
users/{uid}                              # phụ huynh
  displayName, email, createdAt
  pinHash                                # bản kiểm tra PIN (PBKDF2 + salt), dùng cho FR-17

pairCodes/{code}                         # mã QR liên kết, sống 10 phút
  parentUid, childId, expiresAt, deviceUid?   # deviceUid do máy con ghi khi quét

children/{childId}
  parentUid, name, birthYear, avatar
  deviceUid                              # uid ẩn danh của máy con
  deviceName, batteryLevel, lastSeen     # máy con cập nhật mỗi 2 phút; màn hình tắt thì khoảng 10 phút
  paused: bool                           # FR-10

children/{childId}/rules/current         # FR-07, FR-08
  dailyLimitMin: {mon: 120, ..., sun: 180}
  appLimits: {"com.google.android.youtube": 30}
  blockedApps: ["com.example.game"]
  schedules: [{name: "Giờ ngủ", days: [1..7], start: "21:30", end: "06:30"}]
  bonus: {date: "2026-12-11", minutes: 15}     # thêm giờ được duyệt hôm nay
  approvedApps: ["..."]                  # FR-12
  updatedAt

children/{childId}/rules/security       # FR-17
  pinHash                                # bản đồng bộ, chỉ PH ghi, máy con đã ghép được đọc

children/{childId}/usage/{yyyy-MM-dd}    # FR-05, FR-06, FR-15
  totalMin
  apps: {"com.google.android.youtube": {name: "YouTube", min: 42}}
  updatedAt

children/{childId}/requests/{requestId}  # FR-11, FR-12
  type: "extra_time" | "new_app"
  minutes?, packageName?, appName?, reason
  status: "pending" | "approved" | "denied"
  createdAt, resolvedAt?

children/{childId}/location/current      # FR-13
  lat, lng, accuracy, measuredAt, updatedAt
children/{childId}/geofences/{id}        # FR-13
  name, lat, lng, radiusM
children/{childId}/events/{id}           # FR-13, FR-14, FR-16
  type: "sos" | "geofence_enter" | "geofence_exit" | "offline"
        | "permission_lost" | "permission_restored"
  lat?, lng?, geofenceId?, geofenceName?, at?, createdAt, seen: bool
  # at là thời điểm máy con ghi nhận sự kiện vào/ra vùng hoặc thay đổi quyền.
  # Chỉ permission_*: máy con mất / có lại quyền bắt buộc (service Kotlin tự ghi)
  missing: ["usage"] | ["overlay"]       # quyền bị tắt; mỗi quyền một sự kiện riêng
```

Usage gộp theo ngày (một document/ngày) để dashboard chỉ đọc 1 document `usage` mỗi con, còn thống kê (7 ngày này và 7 ngày trước) đọc tối đa 14 document → ít lượt đọc, nằm trong gói miễn phí.

## 2. Security Rules (phác thảo)

Nguyên tắc:
- Phụ huynh (`parentUid == auth.uid`) đọc/ghi mọi thứ của con mình.
- Máy con (`deviceUid == auth.uid`) chỉ **đọc** luật, vùng an toàn; chỉ **ghi** usage, vị trí, yêu cầu, sự kiện và các trường `deviceName`, `batteryLevel`, `lastSeen`. Không bao giờ sửa luật.
- `pairCodes`: máy con chỉ được ghi đúng trường `deviceUid` bằng uid của chính nó, khi mã chưa hết hạn.

```
match /children/{id} {
  function isParent() { return request.auth.uid == get(/databases/$(db)/documents/children/$(id)).data.parentUid; }
  function isDevice() { return request.auth.uid == get(/databases/$(db)/documents/children/$(id)).data.deviceUid; }

  allow read: if isParent() || isDevice();
  allow update: if isParent()
    || (isDevice() && request.resource.data.diff(resource.data).affectedKeys()
          .hasOnly(['deviceName', 'batteryLevel', 'lastSeen']));

  match /rules/{doc}    { allow read: if isParent() || isDevice(); allow write: if isParent(); }
  match /usage/{day}    { allow read: if isParent() || isDevice(); allow write: if isDevice(); }
  match /requests/{r}   { allow read: if isParent() || isDevice();
                          allow create: if isDevice(); allow update: if isParent(); }
  match /events/{e}     { allow read, update: if isParent(); allow create: if isDevice(); }
  // location, geofences tương tự
}
```

Bản đầy đủ viết trong `firestore.rules` khi tạo project, test bằng Firebase Emulator trước khi demo (NFR-06).

## 3. Dữ liệu demo

Script seed (tuần 5) tạo sẵn: 1 tài khoản PH demo, 1 hồ sơ con, usage 7 ngày, 2 vùng an toàn (Trường, Nhà). Không dùng dữ liệu thật của trẻ.
