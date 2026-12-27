/// Hợp đồng Flutter ↔ Kotlin (docs/05-native-bridge.md; người phụ trách: Khánh).
///
/// UI và Provider chỉ biết interface này. Bản thật đi qua `MethodChannel`
/// (`MethodChannelNativeBridge`); bản giả (`FakeNativeBridge`) dùng cho test,
/// emulator và iOS, nơi không có UsageStats.
library;

import 'package:flutter/foundation.dart';

/// Trang cài đặt hệ thống mà người dùng phải tự bật quyền.
enum PermissionType { usage, overlay, notifications, battery, autostart }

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
    this.autostart,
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
      autostart: map['autostart'] as bool?,
    );
  }

  final bool usage;
  final bool overlay;
  final bool notifications;
  final bool batteryIgnored;
  final LocationPermission location;

  /// Quyền "Tự khởi động" của Xiaomi: thiếu nó, service không tự chạy lại sau
  /// khi khởi động máy hay cập nhật app. `null`: máy không có quyền này.
  final bool? autostart;

  @override
  bool operator ==(Object other) =>
      other is PermissionStatus &&
      other.usage == usage &&
      other.overlay == overlay &&
      other.notifications == notifications &&
      other.batteryIgnored == batteryIgnored &&
      other.location == location &&
      other.autostart == autostart;

  @override
  int get hashCode => Object.hash(
    usage,
    overlay,
    notifications,
    batteryIgnored,
    location,
    autostart,
  );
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

/// Trạng thái foreground service giám sát trên máy con (`getMonitoringStatus`).
/// Một lần máy con thiếu quyền bắt buộc (con tắt trong Cài đặt), chưa báo
/// cho phụ huynh. [restoredAt] null khi vẫn đang thiếu.
@immutable
class PermissionIncident {
  const PermissionIncident({
    required this.lostAt,
    this.restoredAt,
    this.missing = const [],
  });

  factory PermissionIncident.fromMap(Map<Object?, Object?> map) {
    final restored = (map['restoredAt'] as num?)?.toInt() ?? 0;
    return PermissionIncident(
      lostAt: DateTime.fromMillisecondsSinceEpoch(
        (map['lostAt'] as num?)?.toInt() ?? 0,
      ),
      restoredAt: restored > 0
          ? DateTime.fromMillisecondsSinceEpoch(restored)
          : null,
      missing: [
        for (final m in (map['missing'] as List<Object?>?) ?? const [])
          m as String,
      ],
    );
  }

  final DateTime lostAt;
  final DateTime? restoredAt;

  /// `"usage"` và/hoặc `"overlay"`.
  final List<String> missing;

  @override
  bool operator ==(Object other) =>
      other is PermissionIncident &&
      other.lostAt == lostAt &&
      other.restoredAt == restoredAt &&
      listEquals(other.missing, missing);

  @override
  int get hashCode => Object.hash(lostAt, restoredAt, Object.hashAll(missing));
}

class MonitoringStatus {
  const MonitoringStatus({
    required this.enabled,
    required this.running,
    this.childId,
    this.lastTotalMinutes = 0,
    this.lastTickAt,
    this.permissionLostAt,
    this.permissionIncidents = const [],
  });

  static const off = MonitoringStatus(enabled: false, running: false);

  factory MonitoringStatus.fromMap(Map<Object?, Object?> map) {
    DateTime? time(String key) {
      final millis = (map[key] as num?)?.toInt() ?? 0;
      return millis > 0 ? DateTime.fromMillisecondsSinceEpoch(millis) : null;
    }

    return MonitoringStatus(
      enabled: map['enabled'] == true,
      running: map['running'] == true,
      childId: map['childId'] as String?,
      lastTotalMinutes: (map['lastTotalMin'] as num?)?.toInt() ?? 0,
      lastTickAt: time('lastTickAt'),
      permissionLostAt: time('permissionLostAt'),
      permissionIncidents: [
        for (final item
            in (map['permissionIncidents'] as List<Object?>?) ?? const [])
          PermissionIncident.fromMap(item! as Map<Object?, Object?>),
      ],
    );
  }

  /// Phụ huynh đã bật giám sát (service sẽ tự chạy lại sau khi khởi động máy).
  final bool enabled;

  /// Service đang chạy ngay lúc này.
  final bool running;
  final String? childId;

  /// Số phút service đo được ở lần gần nhất.
  final int lastTotalMinutes;

  /// Lần đo gần nhất; `null` nếu service chưa đo lần nào.
  final DateTime? lastTickAt;

  /// Lúc service phát hiện máy con thiếu quyền bắt buộc (con tắt trong Cài
  /// đặt); `null` khi đủ quyền. Sẽ gửi lên Firestore để báo phụ huynh.
  final DateTime? permissionLostAt;

  /// Các lần mất quyền chưa báo phụ huynh, kể cả lần con đã bật lại quyền.
  final List<PermissionIncident> permissionIncidents;

  @override
  bool operator ==(Object other) =>
      other is MonitoringStatus &&
      other.enabled == enabled &&
      other.running == running &&
      other.childId == childId &&
      other.lastTotalMinutes == lastTotalMinutes &&
      other.lastTickAt == lastTickAt &&
      other.permissionLostAt == permissionLostAt &&
      listEquals(other.permissionIncidents, permissionIncidents);

  @override
  int get hashCode => Object.hash(
    enabled,
    running,
    childId,
    lastTotalMinutes,
    lastTickAt,
    permissionLostAt,
    Object.hashAll(permissionIncidents),
  );
}

/// Sự kiện service máy con gửi lên qua `kidtime/events` (docs/05-native-bridge.md).
///
/// Chỉ đến khi có màn Flutter đang nghe: lúc app đóng, sự kiện bị bỏ. Thứ gì
/// cần lưu để báo phụ huynh phải đi đường khác (prefs, Firestore), không qua đây.
@immutable
sealed class NativeEvent {
  const NativeEvent();

  /// `null` với loại chưa biết (native mới hơn Dart) hoặc dữ liệu hỏng, để
  /// tầng trên bỏ qua thay vì lỗi cả stream.
  static NativeEvent? fromMap(Object? data) {
    if (data is! Map) return null;
    final packageName = data['packageName'];
    final pkg = packageName is String ? packageName : null;
    switch (data['type']) {
      case 'lock_shown':
        final reason = data['reason'];
        return reason is String
            ? LockShownEvent(reason: reason, packageName: pkg)
            : null;
      case 'warning':
        final minutes = data['minutesLeft'];
        return minutes is num
            ? WarningEvent(minutesLeft: minutes.toInt(), packageName: pkg)
            : null;
      default:
        return null;
    }
  }
}

/// Màn khoá vừa hiện. [reason] là `LockReason.wire` (`lib/domain/rule_engine.dart`).
final class LockShownEvent extends NativeEvent {
  const LockShownEvent({required this.reason, this.packageName});

  final String reason;
  final String? packageName;

  @override
  bool operator ==(Object other) =>
      other is LockShownEvent &&
      other.reason == reason &&
      other.packageName == packageName;

  @override
  int get hashCode => Object.hash(reason, packageName);

  @override
  String toString() => 'LockShownEvent($reason, $packageName)';
}

/// Vừa hiện thông báo "còn [minutesLeft] phút" cho app [packageName] (FR-09).
final class WarningEvent extends NativeEvent {
  const WarningEvent({required this.minutesLeft, this.packageName});

  final int minutesLeft;
  final String? packageName;

  @override
  bool operator ==(Object other) =>
      other is WarningEvent &&
      other.minutesLeft == minutesLeft &&
      other.packageName == packageName;

  @override
  int get hashCode => Object.hash(minutesLeft, packageName);

  @override
  String toString() => 'WarningEvent($minutesLeft, $packageName)';
}

abstract interface class NativeBridge {
  /// Sự kiện từ service (broadcast: nhiều nơi nghe cùng lúc được).
  Stream<NativeEvent> get events;

  Future<PermissionStatus> getPermissionStatus();

  /// Mở trang cài đặt để người dùng tự bật quyền [type].
  Future<void> openPermissionSettings(PermissionType type);

  /// Hiện hộp thoại xin quyền thông báo (Android 13+). Trả về `true` nếu đã
  /// được cấp. `false` khi con từ chối hoặc hệ thống không hiện hộp thoại nữa
  /// (đã từ chối hẳn); khi đó cần [openPermissionSettings].
  Future<bool> requestNotificationPermission();

  /// Ném [NativeBridgeException] với code [NativeBridgeException.permissionDenied]
  /// khi chưa bật Usage Access.
  Future<UsageToday> getUsageToday();

  /// Bật foreground service giám sát cho [childId]. Ném
  /// [NativeBridgeException.permissionDenied] khi chưa bật Usage Access.
  Future<void> startMonitoring(String childId);

  /// Tắt giám sát nếu [pin] hợp lệ; trả về `false` nếu bị từ chối.
  Future<bool> stopMonitoring({String? pin});

  Future<MonitoringStatus> getMonitoringStatus();

  /// Gửi luật xuống service để áp ngay (FR-09, FR-10). [rules] có dạng
  /// `children/{childId}/rules/current` trong docs/04-data-model.md, cộng
  /// `paused`. Service lưu lại nên vẫn áp luật sau khi khởi động lại máy.
  Future<void> updateRules(Map<String, Object?> rules);
}
