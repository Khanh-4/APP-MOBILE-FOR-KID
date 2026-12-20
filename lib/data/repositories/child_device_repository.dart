import 'dart:async';

import 'package:flutter/foundation.dart';

/// Dữ liệu Firestore mà MÁY CON cần (người phụ trách: Khánh).
///
/// Tách khỏi `RulesRepository` (phía phụ huynh, Hợp) vì máy con cần thứ khác:
/// cả `bonus` do duyệt xin thêm giờ ghi và `paused` nằm ở `children/{id}`,
/// gộp thành đúng một Map mà `NativeBridge.updateRules` nhận.
abstract interface class ChildDeviceRepository {
  /// Luật cho service native: `rules/current` cộng `paused`, chỉ giữ các
  /// trường rule engine đọc (xem [deviceRulesFrom]). Phát lại mỗi khi phụ
  /// huynh đổi luật, duyệt thêm giờ hoặc bấm Tạm dừng.
  Stream<Map<String, Object?>> watchDeviceRules(String childId);

  /// Tên con và tên dễ đọc của các app, cho trang chính máy con. Tách khỏi
  /// [watchDeviceRules] vì những thứ này không gửi xuống native.
  Stream<ChildProfile> watchProfile(String childId);
}

/// Phần hồ sơ con mà trang chính máy con hiển thị.
class ChildProfile {
  const ChildProfile({required this.name, this.appNames = const {}});

  /// `children/{id}.name`; rỗng khi phụ huynh chưa đặt.
  final String name;

  /// `rules/current.appNames`: package → tên phụ huynh thấy khi đặt luật.
  final Map<String, String> appNames;

  @override
  bool operator ==(Object other) =>
      other is ChildProfile &&
      other.name == name &&
      mapEquals(other.appNames, appNames);

  @override
  int get hashCode => Object.hash(name, Object.hashAllUnordered(appNames.keys));
}

/// Các trường của `rules/current` mà rule engine (Dart và Kotlin) đọc.
/// `approvedApps` chưa dùng nhưng gửi sẵn cho FR-11 phía máy con.
const deviceRuleFields = [
  'dailyLimitMin',
  'appLimits',
  'blockedApps',
  'schedules',
  'bonus',
  'approvedApps',
];

/// Ghép document `rules/current` ([rulesDoc], null nếu chưa đặt luật) với cờ
/// [paused] thành Map gửi qua MethodChannel.
///
/// Chỉ giữ [deviceRuleFields]: document còn `updatedAt` kiểu `Timestamp` mà
/// MethodChannel không mã hoá được (gửi nguyên document sẽ ném lỗi), và
/// `appNames` chỉ để phụ huynh đọc.
Map<String, Object?> deviceRulesFrom(
  Map<String, Object?>? rulesDoc, {
  required bool paused,
}) => {
  for (final field in deviceRuleFields) field: ?rulesDoc?[field],
  'paused': paused,
};

/// Bản giả trong bộ nhớ, dùng trong test.
class FakeChildDeviceRepository implements ChildDeviceRepository {
  final _controller = StreamController<Map<String, Object?>>.broadcast();

  /// Số listener đang nghe, để test kiểm tra đã huỷ đăng ký.
  int get listenerCount => _listeners;
  int _listeners = 0;

  /// childId được hỏi gần nhất.
  String? watchedChildId;

  /// Giả lập Firestore phát luật mới.
  void emit(Map<String, Object?> rules) => _controller.add(rules);

  /// Giả lập listener Firestore báo lỗi (mất quyền, mất mạng lâu...).
  void emitError(Object error) => _controller.addError(error);

  @override
  Stream<Map<String, Object?>> watchDeviceRules(String childId) {
    watchedChildId = childId;
    late final StreamSubscription<Map<String, Object?>> forward;
    late final StreamController<Map<String, Object?>> out;
    out = StreamController<Map<String, Object?>>(
      onListen: () {
        _listeners++;
        forward = _controller.stream.listen(out.add, onError: out.addError);
      },
      onCancel: () {
        _listeners--;
        forward.cancel();
      },
    );
    return out.stream;
  }

  final _profiles = StreamController<ChildProfile>.broadcast();

  /// Giả lập Firestore phát hồ sơ con mới.
  void emitProfile(ChildProfile profile) => _profiles.add(profile);

  @override
  Stream<ChildProfile> watchProfile(String childId) {
    watchedChildId = childId;
    return _profiles.stream;
  }

  Future<void> dispose() async {
    await _controller.close();
    await _profiles.close();
  }
}
