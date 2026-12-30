# KẾ HOẠCH ĐỒ ÁN – ỨNG DỤNG QUẢN LÝ THỜI GIAN SỬ DỤNG THIẾT BỊ CỦA TRẺ EM

Học phần: Lập trình trên thiết bị di động (CMP177)

| STT | Họ tên | MSSV |
|---|---|---|
| 1 | Cao Duy Quốc Khánh | 2380601019 |
| 2 | Lê Lương Đại Hợp | 2380600761 |
| 3 | Nguyễn Bảo Trân | 2380602295 |

> Bản kế hoạch ban đầu, giữ lại để tham khảo. Tiến độ thật và việc tiếp theo nằm trong [`STATUS.md`](STATUS.md).

---

## 1. Ý tưởng và phạm vi

**Vấn đề:** trẻ dùng điện thoại quá lâu, phụ huynh không biết con dùng app gì, bao lâu, và khó giới hạn mà không phải giằng điện thoại.

**Giải pháp:** **một app Flutter, hai vai trò**:
- **Phụ huynh**: đăng nhập, liên kết máy của con, đặt giới hạn thời gian, xem thống kê, duyệt yêu cầu xin thêm giờ.
- **Trẻ em**: app chạy nền trên máy của con, đo thời gian dùng từng app, gửi dữ liệu lên cloud, **khóa màn hình/khóa app** khi hết giờ hoặc ngoài khung giờ cho phép.

**Phạm vi nền tảng (quan trọng):**
- **Máy trẻ em: chỉ Android.** Đọc thời gian dùng app dùng `UsageStatsManager`, khóa app dùng overlay + foreground service, đều làm được trên Android mà không cần ai duyệt.
- iOS: Screen Time API (FamilyControls) bắt buộc Apple duyệt entitlement → **không làm**, ghi vào mục "Hướng phát triển" của báo cáo. Máy phụ huynh vẫn có thể là iOS/Android vì phần này chỉ là Flutter thuần.

**Tham khảo app trên thị trường (đã kiểm chứng sơ bộ, 12/2026):**

| App | Tính năng tiêu biểu | Nhóm lấy gì |
|---|---|---|
| Google Family Link | Giới hạn thời gian, duyệt app con cài, khóa máy từ xa | Duyệt app mới cài, khóa/mở tức thì |
| Qustodio | Dashboard giám sát, giới hạn theo app, lọc web, vị trí | Dashboard, giới hạn theo app, vị trí |
| OurPact / Kidslox / Kids360 | Lịch khóa/mở app, nút "tạm dừng" nhanh | Khung giờ cấm, nút tạm dừng |
| Findmykids | GPS, vùng an toàn (báo khi con đến/rời trường, nhà), nút SOS | Bản đồ vị trí, vùng an toàn, SOS |
| Kids Place | Màn hình chỉ hiện app được duyệt | Mở rộng: "Chế độ trẻ em" chỉ cho mở app trong danh sách trắng |

**Không làm (ghi vào "Hướng phát triển"):** lọc web/chặn website (cần VPN/DNS riêng), đọc tin nhắn/giám sát mạng xã hội (khó và nhạy cảm quyền riêng tư), máy con chạy iOS, thay launcher màn hình chính.

**Điểm "wow" khi demo (2 điện thoại đặt cạnh nhau):**
1. Phụ huynh hạ giới hạn YouTube xuống 1 phút → máy con khóa YouTube gần như ngay lập tức (realtime).
2. Con bấm "Xin thêm 15 phút" → máy phụ huynh hiện thông báo → bấm Đồng ý → máy con mở khóa.
3. Liên kết hai máy bằng **quét mã QR**.

## 2. Công nghệ đề xuất

| Thành phần | Công nghệ | Mục đích | Bám bài |
|---|---|---|---|
| Mobile | Flutter / Dart | Toàn bộ app | Bài 2–4 |
| Backend + CSDL | Firebase: Auth + Cloud Firestore | Tài khoản, dữ liệu, đồng bộ realtime | Bài 6 (P2), app mẫu Chat |
| State management | **Provider** **[CẦN CHỐT]** | Dùng thống nhất cả app | Bài 7 |
| Lưu cục bộ | shared_preferences (+ sqflite cache dữ liệu usage khi mất mạng) | Vai trò máy, cache | Bài 6 (P1) |
| Native Android | Kotlin qua `MethodChannel` | UsageStats, foreground service, màn hình khóa | — |
| Thư viện | qr_flutter, mobile_scanner, fl_chart, flutter_local_notifications, permission_handler, local_auth, shimmer/flutter_animate | QR, biểu đồ, thông báo, quyền, khóa bằng vân tay/PIN, hiệu ứng | Bài 5, chủ đề thuyết trình |

Lý do chọn Firebase thay vì Supabase: Bài 6 đã có app Chat mẫu dùng Firestore và Auth, và listener realtime của Firestore phù hợp với việc "phụ huynh đổi luật → máy con nhận ngay".

Lý do chọn Provider: dễ nhất trong 3 thư viện Bài 7, cả 3 người đều giải thích được khi vấn đáp. Nếu nhóm thích cấu trúc chặt hơn thì chọn BLoC, nhưng **chỉ chọn một**.

**Thông báo đẩy:** FCM gửi từ server cần Cloud Functions, mà Cloud Functions bắt buộc gói Blaze (phải gắn thẻ thanh toán). Phương án mặc định: máy phụ huynh lắng nghe Firestore realtime và bật `flutter_local_notifications` khi có yêu cầu mới. Nếu nhóm gắn được Blaze thì nâng cấp lên FCM (mở rộng). **[CẦN CHỐT]**

## 3. Danh sách chức năng (15 chức năng, bám theo app thị trường)

| STT | Module | Chức năng | Vai trò | Ưu tiên | Giống app |
|---|---|---|---|---|---|
| 1 | Tài khoản | Đăng ký / đăng nhập phụ huynh (email, Google) | PH | Bắt buộc | |
| 2 | Tài khoản | Chọn vai trò máy lần đầu (Phụ huynh / Trẻ em) | Cả hai | Bắt buộc | |
| 3 | Liên kết | Thêm hồ sơ con, quét QR liên kết, hướng dẫn cấp quyền Android | Cả hai | Bắt buộc | |
| 4 | Giám sát | Thu thập thời gian dùng từng app, đồng bộ lên Firestore | Trẻ | Bắt buộc | Family Link |
| 5 | Giám sát | Dashboard: hôm nay con dùng bao lâu, top app, pin, lần online cuối | PH | Bắt buộc | Qustodio |
| 6 | Luật | Giới hạn tổng thời gian/ngày, giới hạn theo app, chặn hẳn app | PH | Bắt buộc | Qustodio |
| 7 | Luật | Lịch khung giờ cấm (giờ ngủ, giờ học) theo ngày trong tuần | PH | Bắt buộc | OurPact, Kidslox |
| 8 | Khóa | Màn hình khóa khi hết giờ / app bị chặn, cảnh báo trước 5 phút | Trẻ | Bắt buộc | |
| 9 | Khóa | Nút "Tạm dừng" khóa/mở toàn bộ máy con ngay lập tức từ xa | PH | Bắt buộc (wow) | OurPact, Family Link |
| 10 | Yêu cầu | Con xin thêm giờ → phụ huynh duyệt/từ chối realtime | Cả hai | Bắt buộc (wow) | Family Link |
| 11 | Yêu cầu | Con cài app mới → app bị khóa tới khi phụ huynh duyệt | Cả hai | Nên có | Family Link |
| 12 | Vị trí | Xem vị trí con trên bản đồ, vùng an toàn (báo khi con đến/rời trường, nhà) | PH | Nên có (wow) | Findmykids |
| 13 | Vị trí | Nút SOS trên máy con, gửi cảnh báo + vị trí cho phụ huynh | Trẻ | Nên có | Findmykids |
| 14 | Thống kê | Biểu đồ theo ngày / tuần, theo app (fl_chart) | PH | Bắt buộc | Qustodio |
| 15 | Thông báo & bảo mật | Thông báo (sắp hết giờ, yêu cầu mới, SOS, mất kết nối); PIN khóa cài đặt máy con | Cả hai | Bắt buộc | |

Thứ tự ưu tiên khi thiếu thời gian: làm xong hết "Bắt buộc" trước, rồi tới 12–13 (vị trí, SOS), cuối cùng là 11 (duyệt app mới).

Mở rộng nếu dư thời gian: "Chế độ trẻ em" chỉ cho mở app trong danh sách trắng (giống Kids Place), nhiệm vụ đổi thêm giờ, xuất báo cáo PDF, chống gỡ app (Device Admin).

## 4. Phân chia module (3 người, mỗi người sở hữu một phần để tự giải thích khi vấn đáp)

**[CẦN CHỐT]** Phân công dưới đây là đề xuất, cả nhóm có thể đổi.

**Khánh – Máy trẻ em và phần native (khó nhất)**
- Kotlin: đọc UsageStats, foreground service chạy nền, màn hình khóa overlay, phát hiện app đang mở.
- MethodChannel nối Kotlin ↔ Dart.
- Flutter: luồng cấp quyền (Usage Access, Display over other apps, thông báo, tối ưu pin), màn hình khóa, màn hình xin thêm giờ.
- Phát hiện app mới cài (để khóa chờ duyệt), nhận lệnh "Tạm dừng".
- Chức năng: 4, 8, 9 (phía con), 10 và 11 (phía con).

**Hợp – Tài khoản, liên kết, luật và yêu cầu (phía phụ huynh)**
- Firebase Auth, chọn vai trò, quản lý hồ sơ con, QR liên kết.
- Màn hình đặt luật: giới hạn ngày, theo app, lịch giờ cấm, nút Tạm dừng; ghi luật lên Firestore.
- Duyệt yêu cầu xin thêm giờ và duyệt app mới.
- Thiết kế Firestore schema và Security Rules.
- Chức năng: 1, 2, 3, 6, 7, 9 (phía PH), 10 và 11 (phía PH).

**Trân – Dashboard, thống kê, vị trí, thông báo và UI chung**
- Dashboard hôm nay, biểu đồ ngày/tuần (fl_chart).
- Vị trí và vùng an toàn: geolocator + flutter_map (OpenStreetMap, miễn phí, không cần API key), nút SOS.
- Thông báo cục bộ, PIN / local_auth.
- Theme, widget dùng chung, onboarding, hiệu ứng (shimmer/animate).
- Chức năng: 5, 12, 13, 14, 15.

Phần dùng chung (model, service Firestore, Provider gốc) do Hợp dựng khung tuần 1 để hai người kia dùng.

## 5. Kiến trúc và dữ liệu

**Cấu trúc thư mục (feature-first, mỗi người một thư mục):**
```
lib/
  core/        # theme, widgets dùng chung, constants, router
  data/        # models, firestore services, repositories
  features/
    auth/      # Hợp
    pairing/   # Hợp
    rules/     # Hợp
    child/     # Khánh (giám sát, khóa, xin thêm giờ)
    dashboard/ # Trân
    reports/   # Trân
    settings/  # Trân (PIN, thông báo)
android/app/src/main/kotlin/...  # Khánh: UsageStats, service, overlay
```

**Firestore (dự kiến):**
```
parents/{parentId}                      tên, email
children/{childId}                      parentId, tên, deviceId, lastSeen, pairCode
children/{childId}/rules/current        dailyLimitMin, appLimits{pkg: min}, blockedApps[], schedules[]
children/{childId}/usage/{yyyy-MM-dd}   totalMin, apps{pkg: {name, min}}
children/{childId}/requests/{id}        minutes, reason, status(pending/approved/denied), createdAt
```
Luồng realtime: phụ huynh ghi `rules/current` → máy con đang lắng nghe `snapshots()` → service native cập nhật luật → khóa ngay.

## 6. Lộ trình (5 tuần, tính từ khi nhóm chốt kế hoạch)

Git được chấm theo "≥ 3 tuần từ buổi học cuối", nên **mỗi người phải commit ngay tuần 1** và đều đặn mỗi tuần. **[CẦN CHỐT]** ngày buổi học cuối để tính mốc.

| Tuần | Khánh | Hợp | Trân | Mốc |
|---|---|---|---|---|
| 1 | Spike: đọc UsageStats bằng Kotlin, in ra danh sách app + phút | Tạo repo, project Flutter, Firebase, khung thư mục, Provider, Auth | Theme, widget dùng chung, wireframe toàn bộ màn hình (Figma hoặc giấy) | App chạy được, đăng nhập được |
| 2 | Foreground service + đồng bộ usage lên Firestore | Chọn vai trò, hồ sơ con, QR liên kết | Dashboard hôm nay đọc dữ liệu thật | Hai máy liên kết được, phụ huynh thấy số phút thật |
| 3 | Màn hình khóa overlay, áp luật, lệnh Tạm dừng | Màn hình đặt luật, lịch giờ cấm, nút Tạm dừng | Biểu đồ ngày/tuần, thông báo cục bộ | **Luồng chính chạy end-to-end** |
| 4 | Xin thêm giờ (phía con), phát hiện app mới cài | Duyệt yêu cầu + duyệt app mới, Security Rules | Bản đồ vị trí, vùng an toàn, SOS | Đủ chức năng bắt buộc + wow |
| 5 | Sửa lỗi trên máy thật, tối ưu pin | Dữ liệu mẫu, README hướng dẫn chạy | PIN / local_auth, hoàn thiện UI, chụp màn hình báo cáo | Quay thử video, viết báo cáo |

## 7. Rủi ro và cách xử lý

| Rủi ro | Cách xử lý |
|---|---|
| Phần native Android khó, cả nhóm chưa quen Kotlin | Làm spike ngay tuần 1. Có thể dùng plugin có sẵn trên pub.dev (`usage_stats`, `app_usage`) để đọc dữ liệu trước, chỉ tự viết phần khóa |
| Máy Xiaomi/Oppo/Vivo tự kill service chạy nền | Hướng dẫn tắt tối ưu pin trong luồng cấp quyền; demo bằng máy đã cấu hình sẵn |
| Quyền Usage Access / overlay phải bật tay trong Cài đặt | Màn hình hướng dẫn từng bước, nút mở thẳng trang cài đặt |
| Emulator không có dữ liệu usage thật | Dùng ít nhất 1 điện thoại Android thật làm máy con |
| Không có Blaze để gửi FCM | Firestore listener + thông báo cục bộ (mục 2) |
| Trẻ gỡ app hoặc tắt quyền | Ngoài phạm vi chính; phụ huynh thấy "máy con mất kết nối" qua `lastSeen`; Device Admin là mở rộng |
| Demo vùng an toàn phải đi lại thật | Dùng app giả lập vị trí (mock location trong Developer options) để "đưa" máy con ra khỏi vùng an toàn ngay trong video |
| Vị trí nền trên Android cần quyền "Luôn cho phép" | Thêm vào luồng cấp quyền; nếu chưa kịp thì chỉ cập nhật vị trí khi service đang chạy |
| Phạm vi phình to vì muốn giống app thương mại | Giữ đúng thứ tự ưu tiên ở mục 3; app thương mại có đội ngũ lớn, nhóm chỉ cần luồng chính chạy thật |
| Lộ key Firebase | `google-services.json` và `firebase_options.dart` đưa vào `.gitignore`, kèm hướng dẫn tạo trong README |

## 8. Kịch bản demo (≈ 7,5 phút)

1. (0:30) Phụ huynh đăng nhập sẵn, thêm con "Bé An", hiện mã QR.
2. (1:00) Máy con quét QR, cấp quyền (đã cấp trước, chỉ lướt qua).
3. (1:30) Con mở vài app → dashboard phụ huynh cập nhật số phút, biểu đồ.
4. (1:30) **Wow 1:** phụ huynh đặt giới hạn YouTube 1 phút → máy con hiện cảnh báo rồi khóa.
5. (1:30) **Wow 2:** con xin thêm 15 phút → máy phụ huynh hiện thông báo → Đồng ý → máy con mở khóa.
6. (1:00) Khung giờ ngủ, chặn hẳn một game, PIN bảo vệ cài đặt.
7. (0:30) Thống kê tuần.

Chuẩn bị: 2 điện thoại thật (con: Android), tài khoản demo, dữ liệu usage vài ngày, quay màn hình cả 2 máy cùng lúc (scrcpy).

## 9. Việc cần làm ngay (trước khi code)

- [ ] Họp 15 phút chốt các mục **[CẦN CHỐT]**: Provider hay BLoC, phân công, Firebase có gắn Blaze không, ngày buổi học cuối.
- [ ] Kiểm tra mỗi người có điện thoại Android thật không (cần ít nhất 1 máy cho vai trò trẻ em).
- [ ] Mời 2 thành viên vào repo GitHub, để repo public.
- [ ] Vẽ wireframe các màn hình chính.
- [ ] Tạo project Firebase và thêm cả 3 người làm thành viên.
