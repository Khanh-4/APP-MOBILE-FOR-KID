import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../native/native_bridge.dart';

/// Trạng thái số phút dùng hôm nay trên máy con (FR-04, FR-05; người phụ trách: Khánh).
///
/// Spike tuần 1: đọc thẳng từ [NativeBridge]. Tuần 2 sẽ thêm đồng bộ lên
/// Firestore qua foreground service.
class UsageProvider extends ChangeNotifier {
  UsageProvider({required this._bridge}) {
    _eventSub = _bridge.events.listen(
      _onEvent,
      // Kênh sự kiện hỏng (ví dụ iOS không có native) không được làm hỏng màn hình.
      onError: (Object _) {},
    );
  }

  /// Số sự kiện gần nhất giữ lại cho màn debug.
  static const maxRecentEvents = 5;

  final NativeBridge _bridge;
  late final StreamSubscription<NativeEvent> _eventSub;
  final List<NativeEvent> _recentEvents = [];

  bool _isLoading = false;
  String? _errorMessage;
  PermissionStatus? _permissions;
  UsageToday? _usage;
  MonitoringStatus _monitoring = MonitoringStatus.off;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UsageToday? get usage => _usage;

  /// Trạng thái foreground service giám sát (FR-05).
  MonitoringStatus get monitoring => _monitoring;

  /// `null` khi chưa kiểm tra xong lần nào.
  bool? get hasUsagePermission => _permissions?.usage;

  /// Sự kiện service gửi lên khi màn hình đang mở, mới nhất trước.
  List<NativeEvent> get recentEvents => List.unmodifiable(_recentEvents);

  void _onEvent(NativeEvent event) {
    _recentEvents.insert(0, event);
    if (_recentEvents.length > maxRecentEvents) _recentEvents.removeLast();
    _notify();
  }

  /// Kiểm tra quyền rồi đọc số phút. Gọi lại khi người dùng quay về từ Cài đặt.
  Future<void> refresh() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    _notify();
    try {
      _permissions = await _bridge.getPermissionStatus();
      _usage = _permissions!.usage ? await _bridge.getUsageToday() : null;
      _monitoring = await _bridge.getMonitoringStatus();
    } on NativeBridgeException catch (e) {
      _usage = null;
      _errorMessage = e.code == NativeBridgeException.permissionDenied
          ? 'Chưa bật quyền truy cập dữ liệu sử dụng.'
          : 'Không đọc được dữ liệu (${e.code}).';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Bật giám sát nền cho [childId]. Trả về `false` và đặt [errorMessage]
  /// nếu native từ chối (ví dụ chưa bật Usage Access).
  Future<bool> startMonitoring(String childId) async {
    try {
      await _bridge.startMonitoring(childId);
      _errorMessage = null;
      return true;
    } on NativeBridgeException catch (e) {
      _errorMessage = 'Không bật được giám sát (${e.code}).';
      return false;
    } finally {
      _monitoring = await _readMonitoring();
      _notify();
    }
  }

  /// Tắt giám sát; trả về `false` khi PIN bị từ chối.
  Future<bool> stopMonitoring({String? pin}) async {
    bool stopped;
    try {
      stopped = await _bridge.stopMonitoring(pin: pin);
      _errorMessage = stopped ? null : 'PIN không đúng.';
    } on NativeBridgeException catch (e) {
      stopped = false;
      _errorMessage = 'Không tắt được giám sát (${e.code}).';
    }
    _monitoring = await _readMonitoring();
    _notify();
    return stopped;
  }

  /// Gửi một bộ luật thử xuống service (chỉ màn debug dùng, khi chưa có màn
  /// đặt luật của phụ huynh). Trả về `false` và đặt [errorMessage] nếu lỗi.
  Future<bool> applyRules(Map<String, Object?> rules) async {
    try {
      await _bridge.updateRules(rules);
      _errorMessage = null;
      return true;
    } on NativeBridgeException catch (e) {
      _errorMessage = 'Không gửi được luật (${e.code}).';
      return false;
    } finally {
      _notify();
    }
  }

  Future<MonitoringStatus> _readMonitoring() async {
    try {
      return await _bridge.getMonitoringStatus();
    } on NativeBridgeException {
      return _monitoring;
    }
  }

  Future<void> openUsageSettings() =>
      _bridge.openPermissionSettings(PermissionType.usage);

  // refresh() có thể kết thúc sau khi màn hình đã đóng.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _eventSub.cancel();
    super.dispose();
  }
}
