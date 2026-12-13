import 'native_bridge.dart';

/// [NativeBridge] giả trong bộ nhớ, cho test, emulator và iOS.
/// Mặc định đã cấp Usage Access và có dữ liệu mẫu; test có thể đổi
/// [permissions] và [usage] để thử các trường hợp khác.
class FakeNativeBridge implements NativeBridge {
  FakeNativeBridge({PermissionStatus? permissions, UsageToday? usage})
    : permissions = permissions ?? grantedAll,
      usage = usage ?? demoUsage;

  static const grantedAll = PermissionStatus(
    usage: true,
    overlay: true,
    notifications: true,
    batteryIgnored: true,
    location: LocationPermission.always,
  );

  static const demoUsage = UsageToday(
    totalMinutes: 87,
    appMinutes: {
      'com.google.android.youtube': 42,
      'com.roblox.client': 30,
      'com.android.chrome': 15,
    },
  );

  PermissionStatus permissions;
  UsageToday usage;

  /// Các trang cài đặt đã được mở, theo thứ tự (để test kiểm tra).
  final List<PermissionType> openedSettings = [];

  @override
  Future<PermissionStatus> getPermissionStatus() async => permissions;

  @override
  Future<void> openPermissionSettings(PermissionType type) async {
    openedSettings.add(type);
  }

  @override
  Future<UsageToday> getUsageToday() async {
    if (!permissions.usage) {
      throw const NativeBridgeException(NativeBridgeException.permissionDenied);
    }
    return usage;
  }
}
