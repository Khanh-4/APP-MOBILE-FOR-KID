# Tiến độ và việc tiếp theo

> Cập nhật ngày 31/12/2026, sau PR 45. Pull `main` về thì đọc file này trước. Làm xong việc nào thì đánh dấu hoặc xóa dòng đó trong cùng PR.

## Đang ở đâu

- Cả 17 yêu cầu (FR-01 đến FR-17) đều đã có code. Trạng thái từng yêu cầu: [`01-requirements.md`](01-requirements.md).
- Đã thử đạt trên điện thoại thật (Xiaomi): liên kết bằng quét QR, cấp quyền, PIN trên máy con, SOS (cả khi mất mạng), chia sẻ vị trí, đồng bộ mỗi phút, service chạy qua đêm, tự chạy lại và khóa app bị chặn sau khi khởi động máy.
- Trong các lần thử với điện thoại thật, máy phụ huynh vẫn là emulator.

## Sau khi pull về

```bash
flutter pub get
```

PIN, SOS và bản đồ thêm nhiều thư viện mới (`local_auth`, `geolocator`, `flutter_map`, `cryptography`), nên cần dừng hẳn app rồi `flutter run` lại, hot reload không đủ.

## Việc tiếp theo

Xếp theo thứ tự nên làm trước.

### Trân

- [x] FR-16: hộp thông báo hiện khi còn 1–5 phút theo dữ liệu sử dụng đã đồng bộ và khi có yêu cầu chờ duyệt.
- [x] Đưa thẻ SOS lên trước danh sách con trên dashboard, ưu tiên SOS mới nhất.
- [x] Hiện ngày cùng giờ cập nhật vị trí gần nhất.
- [x] Đổi trạng thái SOS đang chờ mạng thành đã gửi khi Firestore xác nhận.
- [ ] Máy con: khi mất mạng, nút SOS bị khóa ở "Đang gửi SOS…" tới lúc có mạng lại (`child_sos_button.dart`). Mở lại nút khi SOS đã vào hàng chờ, để con gửi thêm được vị trí mới.
- [ ] Thử trên máy thật: mở app phụ huynh bằng vân tay; đi qua ranh giới vùng an toàn (có thể dùng app giả lập vị trí).

### Hợp

- [x] [Issue 29](https://github.com/Khanh-4/APP-MOBILE-FOR-KID/issues/29): liên kết lại máy cho hồ sơ con đã có (màn Luật, mục "Máy của con"). Chưa thử trên máy thật.
- [ ] Thông báo yêu cầu mới trên dashboard không tự ẩn: thêm `persist: false` cho `SnackBar` trong `requests_button.dart`.
- [ ] Sửa câu hướng dẫn ở màn Thêm con (`add_child_screen.dart:78`): máy của con quét mã, không phải phụ huynh.
- [ ] FR-01: thử đăng nhập Google trên máy thật (cần SHA-1 của từng máy trong Firebase, xem README).

### Khánh

- [ ] NFR-05: đo pin trọn một ngày dùng bình thường.
- [x] NFR-03: đã thử màn khóa sau khi khởi động lại máy: hiện sau 32 giây kể từ lúc mở khóa.
- [x] FR-05: chu kỳ đồng bộ đã đổi từ 2 phút xuống 1 phút như yêu cầu.

### Cả nhóm

- [x] Nộp link video demo trước 12:00 ngày 31/12/2026.
- [ ] Chụp màn hình cho báo cáo và đánh dấu trong [`06-screens.md`](06-screens.md).
- [ ] Hỏi giảng viên ngày buổi học cuối (mốc tính 3 tuần commit) và quy định dùng AI.
- [ ] Xóa các hồ sơ con dùng để thử trong Firebase Console, cả mục con như `location` và `events` vì có tọa độ thật. Xóa hồ sơ không tự xóa mục con.

## Giới hạn đã biết (nên ghi vào báo cáo)

- Con xóa dữ liệu hoặc gỡ KidTime thì thoát mọi giới hạn. Phụ huynh chỉ thấy máy mất kết nối sau 45 phút.
- Từ lúc bật máy tới khi service chạy lại (khoảng 30–40 giây sau khi mở khóa), KidTime chưa chặn được app nào.
- Sau khi liên kết máy khác, máy cũ không tự về màn quét mã: nó vẫn khóa theo luật đã lưu cuối cùng nhưng không nhận luật mới. Muốn dùng lại máy cũ thì xóa dữ liệu app.
- Đổi sang điện thoại mới giữa ngày thì số phút đã dùng của hôm đó tính theo máy mới. Các ngày trước giữ nguyên.
- Con phải tự bấm chia sẻ vị trí, và bấm lại sau khi mở lại app.
- Thông báo cho phụ huynh chỉ hiện khi app đang mở, chưa có thông báo đẩy.
