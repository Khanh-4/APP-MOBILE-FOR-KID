# 06 – Màn hình và điều hướng (Screens & Navigation)

> Bản nháp. Wireframe chi tiết: Trân vẽ (Figma/giấy) rồi dán ảnh vào `docs/wireframes/`. Cột "Ảnh báo cáo" đánh dấu khi đã chụp màn hình cho báo cáo.

## 1. Luồng điều hướng

```mermaid
flowchart TD
  S[Splash] --> R{Đã chọn vai trò?}
  R -- chưa --> ROLE[Chọn vai trò]
  ROLE --> PL[PH: Đăng nhập / Đăng ký]
  ROLE --> CQ[Con: Quét QR]
  R -- PH --> PH_HOME
  R -- Con --> C_HOME

  PL --> PH_HOME[PH: Danh sách con]
  PH_HOME --> ADD[Thêm con + mã QR]
  PH_HOME --> DASH[Dashboard của con]
  DASH --> RULES[Luật: giới hạn ngày / theo app / chặn]
  DASH --> SCHED[Lịch giờ cấm]
  DASH --> REQ[Yêu cầu chờ duyệt]
  DASH --> STATS[Thống kê]
  DASH --> MAP[Bản đồ + vùng an toàn]
  DASH --> PAUSE((Nút Tạm dừng))
  PH_HOME --> SET[Cài đặt PH: PIN, vân tay, thông báo]

  CQ --> PERM[Con: Cấp quyền từng bước]
  PERM --> C_HOME[Con: Trang chính<br/>thời gian còn lại, SOS]
  C_HOME --> C_REQ[Xin thêm giờ]
  C_HOME --> C_SET[Cài đặt máy con<br/>yêu cầu PIN PH]
  LOCK[Màn hình khóa overlay] --> C_REQ
```

## 2. Danh sách màn hình

| # | Màn hình | Vai trò | FR | Người làm | Ảnh báo cáo |
|---|---|---|---|---|---|
| 1 | Splash / Onboarding | Cả hai | — | Trân | ☐ |
| 2 | Chọn vai trò | Cả hai | FR-02 | Hợp | ☐ |
| 3 | Đăng nhập / Đăng ký / Quên mật khẩu | PH | FR-01 | Hợp | ☐ |
| 4 | Danh sách con | PH | FR-03 | Hợp | ☐ |
| 5 | Thêm con + mã QR | PH | FR-03 | Hợp | ☐ |
| 6 | Dashboard của con (+ nút Tạm dừng) | PH | FR-06, FR-10 | Trân (+ Hợp nút) | ☐ |
| 7 | Luật: giới hạn ngày, theo app, chặn app | PH | FR-07 | Hợp | ☐ |
| 8 | Lịch giờ cấm | PH | FR-08 | Hợp | ☐ |
| 9 | Yêu cầu chờ duyệt (thêm giờ, app mới) | PH | FR-11, FR-12 | Hợp | ☐ |
| 10 | Thống kê (biểu đồ) | PH | FR-15 | Trân | ☐ |
| 11 | Bản đồ + vùng an toàn | PH | FR-13 | Trân | ☐ |
| 12 | Cài đặt PH (PIN, vân tay, thông báo) | PH | FR-16, FR-17 | Trân | ☐ |
| 13 | Quét QR | Con | FR-03 | Hợp | ☐ |
| 14 | Cấp quyền từng bước | Con | FR-04 | Khánh | ☐ |
| 15 | Trang chính máy con (giờ còn lại, SOS) | Con | FR-05, FR-14 | Khánh (+ Trân nút SOS) | ☐ |
| 16 | Màn hình khóa (overlay native) | Con | FR-09 | Khánh | ☐ |
| 17 | Xin thêm giờ | Con | FR-11 | Khánh | ☐ |
| 18 | Nhập PIN để vào cài đặt máy con | Con | FR-17 | Trân | ☐ |

## 3. Nguyên tắc giao diện

- Material 3, một màu chủ đạo thân thiện với trẻ; theme đặt trong `lib/core/theme/`.
- Máy con: chữ to, ít chữ, nhiều icon; màn hình khóa không đáng sợ (minh họa + thời gian mở lại).
- Mọi màn hình tải dữ liệu có trạng thái loading (shimmer), rỗng và lỗi.
