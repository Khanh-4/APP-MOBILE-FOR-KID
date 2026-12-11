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
    this.deviceName,
    this.batteryLevel,
    this.lastSeen,
    this.paused = false,
  });

  final String id;
  final String parentUid;
  final String name;
  final int birthYear;

  /// Các trường do máy con cập nhật; null khi chưa liên kết máy.
  final String? deviceName;
  final int? batteryLevel;
  final DateTime? lastSeen;

  /// FR-10: phụ huynh bấm "Tạm dừng" để khóa máy con ngay.
  final bool paused;

  bool get isPaired => deviceName != null;

  ChildProfile copyWith({
    String? name,
    int? birthYear,
    String? deviceName,
    int? batteryLevel,
    DateTime? lastSeen,
    bool? paused,
  }) {
    return ChildProfile(
      id: id,
      parentUid: parentUid,
      name: name ?? this.name,
      birthYear: birthYear ?? this.birthYear,
      deviceName: deviceName ?? this.deviceName,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      lastSeen: lastSeen ?? this.lastSeen,
      paused: paused ?? this.paused,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChildProfile &&
      other.id == id &&
      other.parentUid == parentUid &&
      other.name == name &&
      other.birthYear == birthYear &&
      other.deviceName == deviceName &&
      other.batteryLevel == batteryLevel &&
      other.lastSeen == lastSeen &&
      other.paused == paused;

  @override
  int get hashCode => Object.hash(
    id,
    parentUid,
    name,
    birthYear,
    deviceName,
    batteryLevel,
    lastSeen,
    paused,
  );
}
