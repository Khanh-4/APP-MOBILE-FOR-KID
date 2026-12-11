# Quy tắc làm việc của nhóm (Contributing)

> Bản nháp. Cả nhóm đọc và đồng ý trước khi bắt đầu code.

## 1. Git workflow

- `main` luôn chạy được và được bảo vệ: **không push thẳng**, chỉ merge qua Pull Request.
- Mỗi việc một nhánh, tách từ `main` mới nhất:
  - `feature/<tên>-<chức-năng>` – ví dụ `feature/hop-pairing-qr`
  - `fix/<tên>-<lỗi>` – ví dụ `fix/khanh-overlay-crash`
  - `docs/<tên>-<nội-dung>` – ví dụ `docs/tran-wireframes`
- Mỗi PR liên kết một Issue (`Closes #12`), cần **1 người khác duyệt** và CI xanh mới được merge.
- Merge kiểu **Squash and merge**; xóa nhánh sau khi merge.
- Nhánh sống ngắn (≤ 3 ngày). Thường xuyên `git pull --rebase origin main`.
- **Mỗi người commit ít nhất 2–3 lần mỗi tuần** (Git được chấm theo lịch sử từng người).

## 2. Quy ước commit (Conventional Commits, tiếng Anh)

```
<type>(<scope>): <mô tả ngắn>
```

- `type`: `feat`, `fix`, `docs`, `style`, `refactor`, `test`, `chore`, `ci`
- `scope`: `auth`, `pairing`, `rules`, `requests`, `child`, `native`, `dashboard`, `reports`, `location`, `settings`
- Ví dụ: `feat(pairing): generate QR code with 10-minute expiry`

## 3. Quy tắc code

- Theo `flutter_lints`; `flutter analyze` sạch; chạy `dart format .` trước khi commit.
- Cấu trúc feature-first như `docs/02-architecture.md`; chỉ sửa thư mục người khác khi đã báo trước.
- Chỉ dùng **Provider** (ADR-004). Widget không gọi Firestore trực tiếp, đi qua repository.
- Đặt tên theo chuẩn Dart: file `snake_case.dart`, class `PascalCase`, biến/hàm `camelCase`.
- Chuỗi hiển thị tiếng Việt; code, tên biến, comment tiếng Anh.
- Không commit bí mật: `google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`, `.env`, keystore.

## 4. Definition of Done

- [ ] Chạy đúng trên **máy thật** (máy con: Android thật)
- [ ] `flutter analyze` sạch, test liên quan pass, CI xanh
- [ ] PR được 1 người duyệt và merge vào `main`
- [ ] Cập nhật trạng thái trong `docs/01-requirements.md`
- [ ] Đã chụp màn hình cho báo cáo (đánh dấu trong `docs/06-screens.md`)

## 5. Quản lý công việc

- Mỗi FR là một Issue trên GitHub, gắn label (`must`/`should`/`could`, tên module) và người phụ trách.
- GitHub Projects: Todo → In progress → In review → Done.
- Họp ngắn mỗi tuần: đã làm gì, sẽ làm gì, đang vướng gì.

## 6. Cài đặt môi trường

Cả nhóm dùng **Flutter 3.47.1 (stable)**, trùng với phiên bản cố định trong CI (`.github/workflows/ci.yml`). Muốn nâng phiên bản thì cả nhóm cùng nâng và sửa CI trong cùng một PR, vì bản mới có thể đổi luật lint (ví dụ Flutter 3.50 đánh dấu `package:flutter/material.dart` là deprecated).

Hướng dẫn chi tiết (cài Flutter, `flutterfire configure`, chạy app) sẽ có trong `README.md` khi tạo project.
