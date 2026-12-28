import 'package:flutter/foundation.dart';

/// Hồ sơ một trẻ, tương ứng document `children/{childId}` (docs/04-data-model.md).
///
/// Bất biến: muốn đổi thì dùng [copyWith] để tạo bản mới.
@immutable
class ChildProfile {
  const ChildProfile({
    required this.id,
    required this.parentUid,
    required this.name,
    required this.birthYear,
    this.avatar,
    this.deviceUid,
    this.deviceName,
    this.batteryLevel,
    this.lastSeen,
    this.paused = false,
    this.fromCache = false,
  });

  final String id;
  final String parentUid;
  final String name;
  final int birthYear;

  /// Khóa avatar có sẵn (`ChildAvatars`), ví dụ `cat`; `null` = chưa chọn.
  final String? avatar;

  /// uid ẩn danh của máy con, gán khi liên kết bằng QR (FR-03).
  final String? deviceUid;

  /// Các trường do máy con cập nhật; null khi chưa liên kết máy.
  final String? deviceName;
  final int? batteryLevel;
  final DateTime? lastSeen;

  /// FR-10: phụ huynh bấm "Tạm dừng" để khóa máy con ngay.
  final bool paused;

  /// true: đọc từ bản lưu trên máy, server chưa xác nhận (vừa mở app hoặc đang
  /// mất mạng), nên [lastSeen] có thể đã cũ. Không lưu lên Firestore.
  final bool fromCache;

  bool get isPaired => deviceUid != null || deviceName != null;

  ChildProfile copyWith({
    String? name,
    int? birthYear,
    String? avatar,
    String? deviceUid,
    String? deviceName,
    int? batteryLevel,
    DateTime? lastSeen,
    bool? paused,
    bool? fromCache,
  }) {
    return ChildProfile(
      id: id,
      parentUid: parentUid,
      name: name ?? this.name,
      birthYear: birthYear ?? this.birthYear,
      avatar: avatar ?? this.avatar,
      deviceUid: deviceUid ?? this.deviceUid,
      deviceName: deviceName ?? this.deviceName,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      lastSeen: lastSeen ?? this.lastSeen,
      paused: paused ?? this.paused,
      fromCache: fromCache ?? this.fromCache,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChildProfile &&
      other.id == id &&
      other.parentUid == parentUid &&
      other.name == name &&
      other.birthYear == birthYear &&
      other.avatar == avatar &&
      other.deviceUid == deviceUid &&
      other.deviceName == deviceName &&
      other.batteryLevel == batteryLevel &&
      other.lastSeen == lastSeen &&
      other.paused == paused &&
      other.fromCache == fromCache;

  @override
  int get hashCode => Object.hash(
    id,
    parentUid,
    name,
    birthYear,
    avatar,
    deviceUid,
    deviceName,
    batteryLevel,
    lastSeen,
    paused,
    fromCache,
  );
}
