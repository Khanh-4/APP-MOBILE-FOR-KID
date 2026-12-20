import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/child_device_repository.dart';
import '../../native/native_bridge.dart';
import 'child_sync.dart';
import 'child_today.dart';

/// Trạng thái trang chính máy con (FR-05; người phụ trách: Khánh).
///
/// Ghép ba nguồn: hồ sơ con trên Firestore (tên, tên app), luật mà
/// [ChildSync] vừa đẩy xuống service, và số phút hôm nay đọc từ native mỗi
/// [refreshEvery]. Luật hay hồ sơ đổi thì tính lại ngay, không chờ lượt đọc.
class ChildTodayProvider extends ChangeNotifier {
  ChildTodayProvider({
    required String childId,
    required ChildDeviceRepository repository,
    required this._sync,
    required this._bridge,
    DateTime Function()? clock,
    this.refreshEvery = const Duration(seconds: 30),
  }) : _clock = clock ?? DateTime.now {
    _profileSub = repository
        .watchProfile(childId)
        .listen(
          _onProfile,
          onError: (Object e) {
            debugPrint('Không tải được hồ sơ con: $e');
          },
        );
    _sync.addListener(_recompute);
    _timer = Timer.periodic(refreshEvery, (_) => refresh());
    unawaited(refresh());
  }

  final ChildSync _sync;
  final NativeBridge _bridge;
  final DateTime Function() _clock;
  final Duration refreshEvery;

  late final StreamSubscription<ChildProfile> _profileSub;
  late final Timer _timer;
  ChildProfile? _profile;
  UsageToday? _usage;
  ChildToday? _today;
  bool _disposed = false;

  /// null khi chưa đủ dữ liệu (chưa có hồ sơ, luật hoặc số phút lần nào).
  ChildToday? get today => _today;

  /// Đọc lại số phút từ native. Gọi được khi app quay lại từ nền.
  Future<void> refresh() async {
    try {
      _usage = await _bridge.getUsageToday();
    } on NativeBridgeException catch (e) {
      // Mất Usage Access: ChildGate sẽ đưa về màn cấp quyền; giữ số cũ.
      debugPrint('Không đọc được số phút hôm nay: ${e.code}');
      return;
    }
    _recompute();
  }

  void _onProfile(ChildProfile profile) {
    _profile = profile;
    _recompute();
  }

  void _recompute() {
    if (_disposed) return;
    final profile = _profile;
    final rules = _sync.rules;
    final usage = _usage;
    if (profile == null || rules == null || usage == null) return;
    _today = ChildToday.fromRules(
      childName: profile.name,
      rules: rules,
      usage: usage,
      appNames: profile.appNames,
      now: _clock(),
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer.cancel();
    _sync.removeListener(_recompute);
    unawaited(_profileSub.cancel());
    super.dispose();
  }
}
