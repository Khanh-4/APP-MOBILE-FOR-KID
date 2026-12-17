import 'package:flutter/foundation.dart';

/// Phụ huynh đã đăng nhập (FR-01), tương ứng document `users/{uid}`
/// trong docs/04-data-model.md.
///
/// Giao diện chỉ dùng lớp này, không dùng thẳng `User` của Firebase, để màn
/// hình và test không phụ thuộc vào Firebase.
@immutable
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    this.displayName,
    this.isAnonymous = false,
  });

  final String uid;
  final String email;

  /// Tên hiển thị nhập lúc đăng ký; có thể null với tài khoản tạo nơi khác.
  final String? displayName;

  /// `true` với máy con: đăng nhập ẩn danh khi quét QR, không phải phụ huynh.
  final bool isAnonymous;

  @override
  bool operator ==(Object other) =>
      other is AppUser &&
      other.uid == uid &&
      other.email == email &&
      other.displayName == displayName &&
      other.isAnonymous == isAnonymous;

  @override
  int get hashCode => Object.hash(uid, email, displayName, isAnonymous);

  @override
  String toString() => 'AppUser($uid, $email)';
}
