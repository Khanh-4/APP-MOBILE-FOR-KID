import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/child_device_repository.dart';
import '../../domain/rule_engine.dart';
import '../../native/native_bridge.dart';

/// Nối máy con đã liên kết với Firestore (FR-04, FR-09, FR-10; Khánh).
///
/// [start] bật service giám sát với childId thật rồi nghe luật trên
/// Firestore; mỗi lần phụ huynh đổi luật, duyệt thêm giờ hoặc bấm Tạm dừng,
/// luật mới được đẩy xuống service qua `updateRules`.
///
/// Listener sống cùng Flutter engine. Khi app bị đóng, service Kotlin tự nghe
/// luật (`FirestoreRules.kt`, ADR-005); bản Dart giữ lại để trang chính biết
/// bộ luật đang áp ([rules]) và để luật tới ngay khi app vừa mở.
class ChildSync extends ChangeNotifier {
  ChildSync({
    required this.childId,
    required this._repository,
    required this._bridge,
  });

  final String childId;
  final ChildDeviceRepository _repository;
  final NativeBridge _bridge;

  StreamSubscription<Map<String, Object?>>? _rulesSub;

  /// Lần gần nhất đẩy luật xuống service thành công.
  DateTime? get rulesSyncedAt => _rulesSyncedAt;
  DateTime? _rulesSyncedAt;

  /// Lỗi gần nhất (bật service hoặc đồng bộ luật); null khi đang ổn.
  String? get errorMessage => _errorMessage;
  String? _errorMessage;

  bool get isStarted => _rulesSub != null;

  /// Luật nhận gần nhất, cùng bộ mà service đang áp; null khi chưa nhận.
  /// Trang chính dùng để tính "còn bao nhiêu phút" khớp với lúc bị khoá.
  Rules? get rules => _rules;
  Rules? _rules;

  /// Gọi được nhiều lần (mỗi lần cấp đủ quyền); chỉ lần đầu có tác dụng.
  Future<void> start() async {
    if (_rulesSub != null) return;
    _rulesSub = _repository
        .watchDeviceRules(childId)
        .listen(_apply, onError: _onRulesError);
    try {
      await _bridge.startMonitoring(childId);
    } on NativeBridgeException catch (e) {
      // Thiếu quyền: ChildGate sẽ đưa con về màn cấp quyền. Luật vẫn được
      // lưu xuống native để áp ngay khi service chạy.
      _setError('Chưa bật được giám sát (${e.code}).');
    }
  }

  Future<void> _apply(Map<String, Object?> rules) async {
    _rules = Rules.fromMap(rules);
    try {
      await _bridge.updateRules(rules);
      _rulesSyncedAt = DateTime.now();
      _errorMessage = null;
      notifyListeners();
    } on NativeBridgeException catch (e) {
      _setError('Không áp được luật mới (${e.code}).');
    }
  }

  /// Mất kết nối hay bị chặn đọc: giữ luật cũ ở native, chỉ báo lỗi.
  void _onRulesError(Object error) {
    debugPrint('Không nghe được luật trên Firestore: $error');
    _setError('Không tải được luật mới, đang dùng luật cũ.');
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  @override
  void dispose() {
    // Chỉ huỷ listener; KHÔNG tắt service, máy con vẫn phải bị giám sát.
    _rulesSub?.cancel();
    super.dispose();
  }
}
