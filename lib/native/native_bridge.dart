/// Hợp đồng Flutter ↔ Kotlin (docs/05-native-bridge.md; người phụ trách: Khánh).
///
/// UI và Provider chỉ biết interface này. Bản thật đi qua `MethodChannel`
/// (`MethodChannelNativeBridge`); bản giả (`FakeNativeBridge`) dùng cho test,
/// emulator và iOS, nơi không có UsageStats.
library;

/// Trang cài đặt hệ thống mà người dùng phải tự bật quyền.
enum PermissionType { usage, overlay, battery }

/// Mức quyền vị trí: chưa cấp, chỉ khi mở app, hoặc luôn cho phép.
enum LocationPermission { none, foreground, always }

/// Lỗi từ phía native, giữ nguyên `code` để UI phân biệt (ví dụ chưa cấp quyền).
class NativeBridgeException implements Exception {
  const NativeBridgeException(this.code, [this.message]);

  /// Mã lỗi Kotlin trả về khi chưa bật Usage Access.
  static const permissionDenied = 'PERMISSION_DENIED';

  final String code;
  final String? message;

  @override
  String toString() => 'NativeBridgeException($code, $message)';
}

/// Trạng thái các quyền mà máy con cần (FR-04).
class PermissionStatus {
  const PermissionStatus({
    required this.usage,
    required this.overlay,
    required this.notifications,
    required this.batteryIgnored,
    required this.location,
  });

  /// Đọc map từ `getPermissionStatus`; khóa thiếu coi như chưa cấp.
  factory PermissionStatus.fromMap(Map<Object?, Object?> map) {
    final location = map['location'];
    return PermissionStatus(
      usage: map['usage'] == true,
      overlay: map['overlay'] == true,
      notifications: map['notifications'] == true,
      batteryIgnored: map['batteryIgnored'] == true,
      location: LocationPermission.values.firstWhere(
        (l) => l.name == location,
        orElse: () => LocationPermission.none,
      ),
    );
  }

  final bool usage;
  final bool overlay;
  final bool notifications;
  final bool batteryIgnored;
  final LocationPermission location;

  @override
  bool operator ==(Object other) =>
      other is PermissionStatus &&
      other.usage == usage &&
      other.overlay == overlay &&
      other.notifications == notifications &&
      other.batteryIgnored == batteryIgnored &&
      other.location == location;

  @override
  int get hashCode =>
      Object.hash(usage, overlay, notifications, batteryIgnored, location);
}

/// Số phút dùng hôm nay, tính từ nửa đêm giờ máy (FR-05).
class UsageToday {
  const UsageToday({required this.totalMinutes, required this.appMinutes});

  /// Đọc map `{totalMin, apps: {pkg: min}}` từ `getUsageToday`.
  factory UsageToday.fromMap(Map<Object?, Object?> map) {
    final apps = (map['apps'] as Map<Object?, Object?>?) ?? const {};
    return UsageToday(
      totalMinutes: (map['totalMin'] as num?)?.toInt() ?? 0,
      appMinutes: {
        for (final entry in apps.entries)
          entry.key as String: (entry.value as num).toInt(),
      },
    );
  }

  final int totalMinutes;

  /// Phút theo package name, ví dụ `{'com.example.game': 30}`.
  final Map<String, int> appMinutes;

  /// Các app sắp xếp giảm dần theo số phút (để hiện danh sách).
  List<MapEntry<String, int>> get appsByMinutesDesc =>
      appMinutes.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

  @override
  bool operator ==(Object other) {
    if (other is! UsageToday || other.totalMinutes != totalMinutes) {
      return false;
    }
    if (other.appMinutes.length != appMinutes.length) return false;
    for (final entry in appMinutes.entries) {
      if (other.appMinutes[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    totalMinutes,
    Object.hashAllUnordered(
      appMinutes.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );
}

abstract interface class NativeBridge {
  Future<PermissionStatus> getPermissionStatus();

  /// Mở trang cài đặt để người dùng tự bật quyền [type].
  Future<void> openPermissionSettings(PermissionType type);

  /// Ném [NativeBridgeException] với code [NativeBridgeException.permissionDenied]
  /// khi chưa bật Usage Access.
  Future<UsageToday> getUsageToday();
}
