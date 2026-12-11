import 'package:flutter/painting.dart';

/// Bảng màu theo bản mẫu giao diện (canvas "KidTime – giao diện mẫu").
/// Phía phụ huynh dùng xanh chàm, phía con dùng cam ấm.
abstract final class AppColors {
  // Nền và chữ chung
  static const background = Color(0xFFF6F7FB);
  static const surface = Color(0xFFFFFFFF);
  static const text = Color(0xFF1B1F3B);
  static const textMuted = Color(0xFF5A6178);
  static const border = Color(0xFFE1E4EF);
  static const track = Color(0xFFECEEF5);
  static const shadow = Color(0x0F1B1F3B);

  // Phụ huynh
  static const primary = Color(0xFF3D5AFE);
  static const primarySoft = Color(0xFFE3E8FF);
  static const primaryDeep = Color(0xFF2A40C4);

  // Phía con
  static const accent = Color(0xFFFF8A3D);
  static const accentSoft = Color(0xFFFFF1E7);
  static const accentBorder = Color(0xFFFFE0CC);
  static const accentDeep = Color(0xFFB4561A);
  static const childBackground = Color(0xFFFFF7F0);
  static const childText = Color(0xFF2B1A0E);
  static const childTextMuted = Color(0xFF7A5236);
  static const childRingTrack = Color(0xFFFFE8D6);

  // Trạng thái
  static const success = Color(0xFF1D7A4E);
  static const successBright = Color(0xFF2BB673);
  static const successSoft = Color(0xFFE6F6EE);
  static const danger = Color(0xFFE5484D);
  static const dangerDeep = Color(0xFFA62B2F);
  static const dangerSoft = Color(0xFFFDECEC);
  static const sos = Color(0xFFD93036);

  // Màn hình khóa
  static const lockBackground = Color(0xFF262B57);
  static const lockCard = Color(0xFF343A72);
  static const lockOutline = Color(0xFF5A62A8);
  static const lockTextMuted = Color(0xFFD5D9F5);
  static const moon = Color(0xFFFFD66B);
  static const star = Color(0xFFFFE9A8);
  static const approved = Color(0xFF9BE8C1);
}
