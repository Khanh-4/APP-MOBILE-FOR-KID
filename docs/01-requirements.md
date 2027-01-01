# 01 – Yêu cầu (Requirements)

> Bản nháp. Mỗi FR tương ứng một dòng trong bảng chức năng của báo cáo. Khi làm xong, cập nhật cột Trạng thái.

## 1. Đối tượng sử dụng (Actors)

| Actor | Mô tả | Thiết bị |
|---|---|---|
| Phụ huynh (Parent) | Có tài khoản, quản lý một hoặc nhiều con | Android hoặc iOS |
| Trẻ em (Child) | Không cần tài khoản riêng; máy được liên kết với phụ huynh | Chỉ Android (API 26+) |
| Hệ thống (System) | Firebase Auth + Firestore, service nền trên máy con | — |

## 2. Yêu cầu chức năng (Functional Requirements)

| Mã | Module | Yêu cầu | Vai trò | Ưu tiên | Người phụ trách | Trạng thái |
|---|---|---|---|---|---|---|
| FR-01 | Tài khoản | Phụ huynh đăng ký, đăng nhập, đăng xuất bằng email/mật khẩu và Google; quên mật khẩu | PH | Must | Hợp | Đã làm (Google: có code, cần cấu hình SHA-1/Firebase, chưa thử máy thật) |
| FR-02 | Tài khoản | Lần đầu mở app, chọn vai trò máy (Phụ huynh / Trẻ em); vai trò lưu cục bộ | Cả hai | Must | Hợp | Đã làm |
| FR-03 | Liên kết | PH tạo hồ sơ con (tên, tuổi, avatar) và sinh mã QR liên kết có hạn 10 phút; máy con quét để liên kết | Cả hai | Must | Hợp | Đã làm (avatar chọn từ bộ có sẵn); đã quét QR bằng camera điện thoại thật. Liên kết lại máy mới cho hồ sơ cũ từ màn Luật (issue 29), chưa thử trên máy thật |
| FR-04 | Liên kết | Máy con hướng dẫn cấp từng quyền Android, kiểm tra lại trạng thái quyền mỗi lần mở app | Trẻ | Must | Khánh | Đã làm: hướng dẫn từng quyền (dữ liệu sử dụng, hiển thị trên app khác, thông báo, chạy nền), kiểm tra lại mỗi lần mở app |
| FR-05 | Giám sát | Máy con thu thập thời gian dùng từng app và đồng bộ lên Firestore tối thiểu mỗi 1 phút khi có mạng | Trẻ | Must | Khánh | Đã làm: service chạy nền ghi số phút hôm nay theo app, pin, lần online cuối lên `children/{id}/usage/{ngày}`, kể cả khi app đã đóng. Khi máy đang được dùng thì ghi mỗi phút; đã thử trên điện thoại thật |
| FR-06 | Giám sát | Dashboard PH: tổng thời gian hôm nay, thời gian còn lại, top 5 app, pin, lần online cuối | PH | Must | Trân | Đã làm: đọc realtime `usage/{ngày}` (tổng thời gian, top 5 app), `rules/current` (thời gian còn lại, gồm giờ được duyệt thêm), pin và lần online cuối từ hồ sơ con |
| FR-07 | Luật | PH đặt giới hạn tổng/ngày (có thể khác nhau theo thứ trong tuần), giới hạn theo app, chặn hẳn app | PH | Must | Hợp | Đã làm: PH lưu Firestore; service máy con nghe `rules/current` realtime và áp luật, kể cả khi app đã đóng |
| FR-08 | Luật | PH đặt lịch khung giờ cấm (giờ ngủ, giờ học), lặp theo thứ trong tuần | PH | Must | Hợp | Đã làm: PH lưu Firestore; máy con khoá trong khung giờ cấm, kể cả khi app đã đóng |
| FR-09 | Khóa | Máy con hiện màn hình khóa khi hết giờ, app bị chặn hoặc trong giờ cấm; cảnh báo trước 5 phút và 1 phút | Trẻ | Must | Khánh | Đã làm: khoá bằng overlay khi hết giờ, app bị chặn, giờ cấm, tạm dừng; cảnh báo trước 5 và 1 phút |
| FR-10 | Khóa | PH bấm "Tạm dừng" để khóa/mở toàn bộ máy con ngay lập tức | Cả hai | Must | Hợp + Khánh | Đã làm: PH ghi `paused`; service máy con nghe `children/{id}` và khoá/mở ngay, kể cả khi app đã đóng |
| FR-11 | Yêu cầu | Con gửi yêu cầu thêm 15/30/60 phút kèm lý do; PH duyệt/từ chối; kết quả áp dụng ngay | Cả hai | Must | Hợp + Khánh | Đã làm: con gửi, PH duyệt realtime, cộng `rules.bonus`; máy con áp dụng ngay (cả khi app đã đóng) |
| FR-12 | Yêu cầu | App mới cài trên máy con bị khóa tới khi PH duyệt | Cả hai | Could | Hợp + Khánh | Đã làm: máy con khoá app không phải app hệ thống cài sau lần đầu bật giám sát (gỡ rồi cài lại cũng tính là mới), tự gửi yêu cầu `new_app`; PH duyệt → `rules.approvedApps` → mở khoá; bị từ chối thì con bấm "Xin bố mẹ lại" |
| FR-13 | Vị trí | PH xem vị trí hiện tại của con trên bản đồ; tạo vùng an toàn (tâm + bán kính); nhận thông báo khi con vào/ra vùng | PH | Should | Trân | Đã làm: máy con bật chia sẻ vị trí trong app; phụ huynh xem bản đồ, lưu vùng an toàn và nhận sự kiện vào/ra qua Firestore. Đã thử chia sẻ từ điện thoại thật, chưa thử đi qua ranh giới vùng |
| FR-14 | Vị trí | Con bấm SOS: gửi cảnh báo kèm vị trí, PH nhận thông báo ưu tiên cao | Cả hai | Should | Trân | Đã làm: máy con gửi SOS qua Firestore, kèm tọa độ nếu lấy được, mất mạng thì tự gửi khi có mạng lại; phụ huynh thấy cảnh báo ưu tiên cao trên dashboard và hộp thông báo khi mở app. Đã thử từ điện thoại thật |
| FR-15 | Thống kê | Biểu đồ theo ngày (7 ngày) và theo app; so sánh với tuần trước | PH | Must | Trân | Đã làm: đọc 14 ngày `usage` từ Firestore; ngày thiếu số liệu hiện "—", tuần nào chưa có số liệu thì báo chưa so sánh được |
| FR-16 | Thông báo | PH nhận thông báo: con sắp hết giờ, có yêu cầu mới, SOS, ra/vào vùng an toàn, máy con mất kết nối > 45 phút hoặc tắt/bật lại quyền | PH | Must | Trân | Đã làm trong app: hộp thông báo đọc `events` để hiện SOS, vào/ra vùng an toàn và tắt/bật lại quyền. App báo mất kết nối từ `lastSeen`, báo sắp hết giờ từ dữ liệu sử dụng đã đồng bộ khi còn 1–5 phút, và hiện yêu cầu chờ duyệt. Hai thông báo mới giữ trạng thái đã đọc trong phiên mở app. |
| FR-17 | Bảo mật | Vào phần cài đặt trên máy con phải nhập PIN phụ huynh; app PH có thể mở bằng vân tay | Cả hai | Must | Trân | Đã làm: PIN đặt ở máy phụ huynh, đồng bộ sang máy con; đã thử nhập sai và đúng trên điện thoại thật. Máy phụ huynh Android xác thực bằng vân tay khi mở phiên mới nếu đã bật tùy chọn, chưa thử trên máy thật |

Ưu tiên theo MoSCoW: **Must** (bắt buộc cho demo) → **Should** → **Could**. Báo cáo cần 8–15 dòng: có thể gộp FR-01/02 và FR-03/04 khi lập bảng.

**Ngoài phạm vi:** lọc web, giám sát tin nhắn/mạng xã hội, máy con iOS, thay launcher, chống gỡ app.

## 3. Yêu cầu phi chức năng (Non-functional Requirements)

| Mã | Nhóm | Yêu cầu | Cách kiểm chứng |
|---|---|---|---|
| NFR-01 | Realtime | Thay đổi luật hoặc lệnh Tạm dừng có hiệu lực trên máy con ≤ 5 giây khi cả hai máy có mạng | Bấm giờ khi demo |
| NFR-02 | Hiệu năng | Màn hình khóa hiện ≤ 2 giây sau khi con mở app bị chặn | Thử trên máy thật |
| NFR-03 | Tin cậy | Service nền chạy liên tục ≥ 8 giờ không bị hệ điều hành dừng (sau khi đã tắt tối ưu pin) | Để máy qua đêm, kiểm tra `lastSeen` |
| NFR-04 | Offline | Mất mạng: máy con vẫn áp luật đã cache và lưu usage cục bộ, đồng bộ lại khi có mạng | Bật chế độ máy bay |
| NFR-05 | Pin | Service nền tiêu thụ ≤ 5% pin/ngày | `adb shell dumpsys batterystats` (không dựa vào % pin: máy Xiaomi đo thử vẫn báo 100% sau 8 giờ chạy bằng pin) |
| NFR-06 | Bảo mật | Security Rules: PH chỉ đọc/ghi dữ liệu con mình; máy con chỉ ghi usage/requests/location của chính nó, không sửa luật | Firebase Emulator / Rules Playground |
| NFR-07 | Bảo mật | Không có API key, `google-services.json`, mật khẩu trong repo | Kiểm tra trước mỗi PR |
| NFR-08 | Quyền riêng tư | Chỉ thu thập dữ liệu cần thiết; giải thích lý do từng quyền; máy con luôn hiện thông báo "Đang được phụ huynh quản lý" | `07-permissions.md` |
| NFR-09 | Khả dụng | Giao diện tiếng Việt; nút ≥ 48dp; màn hình khóa thân thiện với trẻ | Review UI |
| NFR-10 | Tương thích | Máy con: Android 8.0 (API 26)+. Máy PH: Android 8.0+ / iOS 14+ | Thử trên máy của nhóm |
| NFR-11 | Bảo trì | Một thư viện quản lý trạng thái; cấu trúc feature-first; `flutter analyze` sạch | CI |
| NFR-12 | Kiểm thử | Rule engine (tính giờ còn lại, quyết định khóa) có unit test; CI chạy test mỗi PR | CI |

### Kết quả đo qua đêm (NFR-03, NFR-05)

Đo đêm 27 rạng 28/12/2026 trên Xiaomi 2107113SG (Android 14, HyperOS 1.0), bản debug, đã bật "Chạy nền" và "Tự khởi động". Máy bật Wi-Fi, gần như không dùng (màn hình sáng tổng cộng khoảng 10 phút).

| Mã | Kết quả | Kết luận |
|---|---|---|
| NFR-03 | Service chạy liên tục từ 19:07 đến lúc kiểm tra 07:06 (gần 12 giờ), trong đó 8 giờ 9 phút chạy bằng pin; tiến trình không bị dừng lần nào | Đạt |
| NFR-05 | Trong 8 giờ 9 phút chạy bằng pin, Android ước tính KidTime dùng 0,45 mAh trên 222 mAh của cả máy (khoảng 0,2%) | Rất thấp khi máy nằm yên; chưa đo trọn một ngày dùng bình thường |

Lần báo online: khi máy ngủ sâu, Android giãn báo thức 10 phút thành khoảng 20 phút, có lúc 28,5 phút (theo nhật ký pin, có thể sót vài lần). App phụ huynh mở suốt đêm không báo mất kết nối lần nào, nhưng mức 30 phút của FR-16 lúc đó khá sát, nên sau đã nâng lên 45 phút.

### Kết quả khởi động lại máy (NFR-03)

Thử ngày 28/12/2026 trên cùng máy Xiaomi và cùng bản debug, một lần, không mở KidTime sau khi khởi động.

| Mốc | Kết quả |
|---|---|
| Mở khoá máy lần đầu | khoảng 19:26:30 |
| Service giám sát tự chạy | 19:27:10 (khoảng 40 giây sau khi mở khoá) |
| Nhận luật từ Firestore | 19:27:11 |
| App phụ huynh thấy máy con | online lúc 19:38, có pin và số phút đã dùng |

Giới hạn: từ lúc bật máy tới khi service chạy lại, KidTime chưa chặn được app nào.

Thử lại ngày 31/12/2026 trên cùng máy với bản release, một lần: chặn YouTube, khởi động lại máy, mở YouTube ngay sau khi mở khoá và không mở KidTime. Màn khoá hiện sau 32 giây, cùng lúc service chạy lại. Trước khi khởi động lại, màn khoá hiện trong khoảng 1 giây sau khi mở YouTube.
