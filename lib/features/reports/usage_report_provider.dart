import 'dart:async';

import 'package:flutter/foundation.dart';

import 'usage_report.dart';

/// Holds loading, error, and realtime report state for FR-15.
class UsageReportProvider extends ChangeNotifier {
  UsageReportProvider({required this._loadReport}) {
    _subscribe();
  }

  final Stream<UsageReport> Function() _loadReport;
  StreamSubscription<UsageReport>? _subscription;
  UsageReport? _report;
  bool _isLoading = true;
  String? _errorMessage;
  bool _disposed = false;

  UsageReport? get report => _report;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void retry() {
    if (_disposed) return;
    _subscription?.cancel();
    _subscription = null;
    _isLoading = true;
    _errorMessage = null;
    _notify();
    _subscribe();
  }

  void _subscribe() {
    _subscription?.cancel();
    try {
      _subscription = _loadReport().listen(
        (data) {
          _report = data;
          _isLoading = false;
          _errorMessage = null;
          _notify();
        },
        onError: (Object error) {
          debugPrint('watchReport lỗi: $error');
          _isLoading = false;
          _errorMessage = 'Không tải được dữ liệu thống kê. Kiểm tra kết nối mạng rồi thử lại.';
          _notify();
        },
        onDone: () {
          if (_isLoading) {
            _isLoading = false;
            _notify();
          }
        },
      );
    } catch (error) {
      debugPrint('watchReport lỗi: $error');
      _isLoading = false;
      _errorMessage =
          'Không tải được dữ liệu thống kê. Kiểm tra kết nối mạng rồi thử lại.';
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
