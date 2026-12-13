import 'package:flutter/foundation.dart';

import '../../native/native_bridge.dart';

/// Trạng thái số phút dùng hôm nay trên máy con (FR-04, FR-05; người phụ trách: Khánh).
///
/// Spike tuần 1: đọc thẳng từ [NativeBridge]. Tuần 2 sẽ thêm đồng bộ lên
/// Firestore qua foreground service.
class UsageProvider extends ChangeNotifier {
  UsageProvider({required this._bridge});

  final NativeBridge _bridge;

  bool _isLoading = false;
  String? _errorMessage;
  PermissionStatus? _permissions;
  UsageToday? _usage;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UsageToday? get usage => _usage;

  /// `null` khi chưa kiểm tra xong lần nào.
  bool? get hasUsagePermission => _permissions?.usage;

  /// Kiểm tra quyền rồi đọc số phút. Gọi lại khi người dùng quay về từ Cài đặt.
  Future<void> refresh() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    _notify();
    try {
      _permissions = await _bridge.getPermissionStatus();
      _usage = _permissions!.usage ? await _bridge.getUsageToday() : null;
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

  Future<void> openUsageSettings() =>
      _bridge.openPermissionSettings(PermissionType.usage);

  // refresh() có thể kết thúc sau khi màn hình đã đóng.
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
