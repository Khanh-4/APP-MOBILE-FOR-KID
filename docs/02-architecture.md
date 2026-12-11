# 02 – Kiến trúc (Architecture)

> Bản nháp. Sơ đồ viết bằng Mermaid, GitHub tự hiển thị thành hình.

## 1. Tổng thể hệ thống

```mermaid
flowchart LR
  subgraph Parent["Máy phụ huynh (Android/iOS)"]
    PA[Flutter app<br/>vai trò Phụ huynh]
  end
  subgraph Child["Máy trẻ em (Android)"]
    CA[Flutter app<br/>vai trò Trẻ em]
    NS[Native Kotlin<br/>Foreground Service<br/>UsageStats + Overlay]
    CA <-- MethodChannel / EventChannel --> NS
  end
  subgraph Firebase
    AUTH[Firebase Auth]
    FS[(Cloud Firestore)]
  end
  PA -- đăng nhập --> AUTH
  CA -- đăng nhập ẩn danh<br/>sau khi quét QR --> AUTH
  PA <-- luật, lệnh, duyệt yêu cầu<br/>(realtime snapshots) --> FS
  CA <-- usage, vị trí, yêu cầu, SOS<br/>(realtime snapshots) --> FS
```

Không có server riêng: Firestore vừa là CSDL vừa là kênh realtime giữa hai máy. Thông báo cho phụ huynh do chính app phụ huynh tạo bằng `flutter_local_notifications` khi listener nhận dữ liệu mới (xem ADR-003).

## 2. Các lớp trong app Flutter

```mermaid
flowchart TB
  UI[Presentation<br/>Screens + Widgets] --> ST[State<br/>Provider / ChangeNotifier]
  ST --> RP[Repositories<br/>interface theo domain]
  RP --> DS1[Firestore data source]
  RP --> DS2[Local: shared_preferences / sqflite]
  RP --> DS3[Native bridge<br/>MethodChannel]
  ST --> DM[Domain<br/>models + rule engine thuần Dart]
```

- **Presentation** chỉ đọc state và gọi hàm của state, không gọi Firestore trực tiếp.
- **State (Provider)**: mỗi feature một `ChangeNotifier`.
- **Repository**: interface + một bản cài đặt; khi test thay bằng bản giả (fake).
- **Domain / rule engine**: Dart thuần, không phụ thuộc Flutter hay Firebase → dễ unit test. Quyết định "có khóa không, còn bao nhiêu phút".

## 3. Cấu trúc thư mục

```
lib/
  main.dart
  app.dart                 # MaterialApp, router, theme, provider gốc
  core/                    # theme, widgets dùng chung, constants, utils     (Trân)
  data/                    # models, repositories, firestore/local sources  (Hợp)
  domain/                  # rule engine, entities                          (Khánh)
  native/                  # wrapper MethodChannel                          (Khánh)
  features/
    auth/                  # FR-01, FR-02                                   (Hợp)
    pairing/               # FR-03                                          (Hợp)
    rules/                 # FR-07, FR-08, FR-10 phía PH                    (Hợp)
    requests/              # FR-11, FR-12 phía PH                           (Hợp)
    child/                 # FR-04, FR-05, FR-09, phía con của FR-10..12    (Khánh)
    dashboard/             # FR-06                                          (Trân)
    reports/               # FR-15                                          (Trân)
    location/              # FR-13, FR-14                                   (Trân)
    settings/              # FR-16, FR-17                                   (Trân)
android/app/src/main/kotlin/.../  # service, overlay, usage, channel         (Khánh)
test/                      # cấu trúc giống lib/
```

## 4. Luồng chính

### 4.1 Liên kết máy (FR-03)

```mermaid
sequenceDiagram
  participant P as App PH
  participant F as Firestore
  participant C as App con
  P->>F: tạo children/{childId}, pairCodes/{code} (hết hạn 10')
  P->>P: hiện QR chứa code
  C->>C: quét QR
  C->>F: signInAnonymously, ghi deviceUid vào pairCodes/{code}
  F-->>P: snapshot: máy con đã quét
  P->>F: gán children/{childId}.deviceUid, xóa pairCodes/{code}
  F-->>C: snapshot: liên kết thành công → bắt đầu service
```

### 4.2 Đổi luật / Tạm dừng (FR-07, FR-10) – điểm wow

```mermaid
sequenceDiagram
  participant P as App PH
  participant F as Firestore
  participant C as App con (Dart)
  participant N as Service native
  P->>F: cập nhật children/{id}/rules/current
  F-->>C: snapshots() nhận luật mới (≤ vài giây)
  C->>N: MethodChannel updateRules(json)
  N->>N: kiểm tra app đang mở theo luật mới
  N->>N: hiện overlay khóa nếu vi phạm
```

### 4.3 Xin thêm giờ (FR-11)

```mermaid
sequenceDiagram
  participant N as Service native
  participant C as App con
  participant F as Firestore
  participant P as App PH
  N->>C: con bấm "Xin thêm giờ" trên màn hình khóa
  C->>F: tạo requests/{id} status=pending
  F-->>P: snapshot → local notification
  P->>F: status=approved, rules.bonusMinutes += 15
  F-->>C: snapshot luật mới
  C->>N: updateRules → gỡ overlay
```

## 5. Vì sao service phải là native

Flutter không chạy liên tục khi app bị đóng, và không có API Dart để đọc `UsageStatsManager` hay vẽ overlay lên app khác. Vì vậy phần "luôn chạy" (đo thời gian, phát hiện app đang mở, khóa) nằm trong **Foreground Service Kotlin**. Service giữ bản cache luật gần nhất nên vẫn khóa đúng khi app Flutter đã bị tắt hoặc mất mạng (NFR-04).

Lưu ý: khi app Flutter bị tắt hẳn, listener Firestore phía Dart cũng dừng. Vì vậy service native cần tự giữ listener Firestore (Firebase Android SDK) hoặc giữ Flutter engine chạy nền. **[CẦN CHỐT]** sau spike tuần 1 của Khánh. Hợp đồng giao tiếp: `05-native-bridge.md`.
