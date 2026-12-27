import 'package:flutter/foundation.dart';

import '../../native/native_bridge.dart';

/// Các bước cấp quyền trên máy con, theo thứ tự hiện trên màn hình (FR-04).
enum PermissionStep {
  /// Đo thời gian dùng app (FR-05). Thiếu thì không làm được gì.
  usage(required: true),

  /// Vẽ màn khóa đè lên app khác (FR-08).
  overlay(required: true),

  /// Thông báo cố định của service, cảnh báo sắp hết giờ. Thiếu thì service
  /// vẫn chạy, chỉ là con không thấy cảnh báo.
  notifications(required: false),

  /// Tránh hệ thống dừng service (NFR-03), nhất là máy Xiaomi/Oppo/Vivo.
  battery(required: false),

  /// Chỉ máy Xiaomi: cho service tự chạy lại sau khi khởi động máy (NFR-03).
  autostart(required: false);

  const PermissionStep({required this.required});

  /// Bắt buộc mới được vào trang chính; không bắt buộc thì có thể bỏ qua.
  final bool required;

  /// Máy này có quyền đó không; không có thì không hiện bước này.
  bool isAvailable(PermissionStatus status) =>
      this != PermissionStep.autostart || status.autostart != null;

  bool isGranted(PermissionStatus status) => switch (this) {
    PermissionStep.usage => status.usage,
    PermissionStep.overlay => status.overlay,
    PermissionStep.notifications => status.notifications,
    PermissionStep.battery => status.batteryIgnored,
    PermissionStep.autostart => status.autostart ?? false,
  };
}

/// Trạng thái luồng cấp quyền trên máy con (FR-04; người phụ trách: Khánh).
///
/// Kiểm tra lại mỗi khi [refresh] (lúc mở app và lúc quay lại từ Cài đặt).
/// [showSetup] quyết định `ChildGate` hiện màn cấp quyền hay trang chính.
class PermissionSetupProvider extends ChangeNotifier {
  PermissionSetupProvider({required this._bridge});

  final NativeBridge _bridge;

  PermissionStatus? _status;
  bool _isLoading = false;
  String? _errorMessage;
  bool _dismissed = false;
  bool _disposed = false;

  /// `null` khi chưa kiểm tra lần nào.
  PermissionStatus? get status => _status;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Các bước có trên máy này, theo thứ tự hiện trên màn hình.
  List<PermissionStep> get steps {
    final status = _status;
    if (status == null) return const [];
    return [
      for (final step in PermissionStep.values)
        if (step.isAvailable(status)) step,
    ];
  }

  bool isGranted(PermissionStep step) =>
      _status != null && step.isGranted(_status!);

  bool get requiredGranted =>
      PermissionStep.values.where((s) => s.required).every(isGranted);

  bool get allGranted => _status != null && steps.every(isGranted);

  int get grantedCount => steps.where(isGranted).length;

  /// Hiện màn cấp quyền khi thiếu quyền bắt buộc, hoặc khi còn thiếu quyền
  /// khuyến nghị mà con chưa bấm "Tiếp tục" trong lần mở app này.
  bool get showSetup =>
      _status != null && (!requiredGranted || (!allGranted && !_dismissed));

  Future<void> refresh() async {
    if (_isLoading) return;
    _isLoading = true;
    _notify();
    try {
      _status = await _bridge.getPermissionStatus();
      _errorMessage = null;
      // Quyền bắt buộc bị tắt trong lúc dùng app: quay lại màn cấp quyền.
      if (!requiredGranted) _dismissed = false;
    } on NativeBridgeException catch (e) {
      _errorMessage = 'Không kiểm tra được quyền (${e.code}).';
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  /// Xin quyền cho [step]: thông báo thì hiện hộp thoại trước, các quyền còn
  /// lại phải bật trong Cài đặt nên mở thẳng trang tương ứng.
  Future<void> grant(PermissionStep step) async {
    try {
      if (step == PermissionStep.notifications) {
        final granted = await _bridge.requestNotificationPermission();
        if (!granted) {
          await _bridge.openPermissionSettings(PermissionType.notifications);
        }
      } else {
        await _bridge.openPermissionSettings(_typeOf(step));
      }
    } on NativeBridgeException catch (e) {
      _errorMessage = 'Không mở được cài đặt (${e.code}).';
      _notify();
    }
    // Hộp thoại thông báo không rời app nên không có sự kiện resume để làm mới.
    await refresh();
  }

  /// Bỏ qua các quyền khuyến nghị còn thiếu; chỉ có tác dụng khi đủ quyền bắt buộc.
  void continueToHome() {
    if (!requiredGranted) return;
    _dismissed = true;
    _notify();
  }

  static PermissionType _typeOf(PermissionStep step) => switch (step) {
    PermissionStep.usage => PermissionType.usage,
    PermissionStep.overlay => PermissionType.overlay,
    PermissionStep.notifications => PermissionType.notifications,
    PermissionStep.battery => PermissionType.battery,
    PermissionStep.autostart => PermissionType.autostart,
  };

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
