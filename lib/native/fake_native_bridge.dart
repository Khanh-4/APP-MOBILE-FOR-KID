import 'dart:async';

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

  MonitoringStatus monitoring = MonitoringStatus.off;

  /// `false` để giả lập PIN sai khi gọi [stopMonitoring].
  bool allowStop = true;

  /// PIN nhận được ở các lần gọi [stopMonitoring].
  final List<String?> stopPins = [];

  @override
  Future<PermissionStatus> getPermissionStatus() async => permissions;

  @override
  Future<void> openPermissionSettings(PermissionType type) async {
    openedSettings.add(type);
  }

  /// `true` để giả lập con bấm "Không cho phép" ở hộp thoại thông báo.
  bool denyNotificationDialog = false;

  @override
  Future<bool> requestNotificationPermission() async {
    if (!denyNotificationDialog) {
      permissions = PermissionStatus(
        usage: permissions.usage,
        overlay: permissions.overlay,
        notifications: true,
        batteryIgnored: permissions.batteryIgnored,
        location: permissions.location,
        autostart: permissions.autostart,
      );
    }
    return permissions.notifications;
  }

  @override
  Future<UsageToday> getUsageToday() async {
    if (!permissions.usage) {
      throw const NativeBridgeException(NativeBridgeException.permissionDenied);
    }
    return usage;
  }

  @override
  Future<void> startMonitoring(String childId) async {
    if (!permissions.usage) {
      throw const NativeBridgeException(NativeBridgeException.permissionDenied);
    }
    monitoring = MonitoringStatus(
      enabled: true,
      running: true,
      childId: childId,
      lastTotalMinutes: usage.totalMinutes,
    );
  }

  @override
  Future<bool> stopMonitoring({String? pin}) async {
    stopPins.add(pin);
    if (!allowStop) return false;
    monitoring = MonitoringStatus.off;
    return true;
  }

  @override
  Future<MonitoringStatus> getMonitoringStatus() async => monitoring;

  final _events = StreamController<NativeEvent>.broadcast();

  @override
  Stream<NativeEvent> get events => _events.stream;

  /// Giả lập service gửi một sự kiện (test, demo trên emulator).
  void emit(NativeEvent event) => _events.add(event);

  /// Luật nhận được gần nhất qua [updateRules]; null nếu chưa nhận.
  Map<String, Object?>? rules;

  @override
  Future<void> updateRules(Map<String, Object?> rules) async {
    this.rules = rules;
  }
}
