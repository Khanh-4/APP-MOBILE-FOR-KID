import 'dart:async';

import '../models/child_rules.dart';

/// Đọc và lưu luật của một con (FR-07, FR-08; người phụ trách: Hợp).
///
/// Máy con dùng [watchRules] để nhận luật mới realtime rồi chuyển cho service
/// native qua `NativeBridge.updateRules`.
abstract interface class RulesRepository {
  /// Luật hiện tại; phát [ChildRules.empty] khi chưa đặt luật nào.
  Stream<ChildRules> watchRules(String childId);

  /// Ghi đè các trường trong [ChildRules.editableFields], giữ nguyên phần
  /// còn lại của document (ví dụ `bonus` do duyệt xin thêm giờ ghi).
  Future<void> saveRules(String childId, ChildRules rules);
}

/// Bản giả trong bộ nhớ, dùng trong test.
class FakeRulesRepository implements RulesRepository {
  FakeRulesRepository({Map<String, ChildRules>? seed}) : _rules = {...?seed};

  final Map<String, ChildRules> _rules;
  final _changes = StreamController<String>.broadcast();

  /// Số lần [saveRules] được gọi, để test kiểm tra.
  int saveCount = 0;

  /// Gán thì lần lưu tiếp theo ném lỗi này.
  Object? nextSaveError;

  ChildRules rulesOf(String childId) => _rules[childId] ?? ChildRules.empty;

  @override
  Stream<ChildRules> watchRules(String childId) {
    StreamSubscription<String>? forward;
    late final StreamController<ChildRules> controller;
    controller = StreamController<ChildRules>(
      onListen: () {
        controller.add(rulesOf(childId));
        forward = _changes.stream
            .where((id) => id == childId)
            .listen((_) => controller.add(rulesOf(childId)));
      },
      // Không trả Future của cancel(): Stream.first sẽ chờ nó và làm treo
      // testWidgets (Future đó hoàn tất ngoài vùng thời gian giả).
      onCancel: () {
        forward?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<void> saveRules(String childId, ChildRules rules) async {
    final error = nextSaveError;
    if (error != null) {
      nextSaveError = null;
      throw error;
    }
    saveCount++;
    _rules[childId] = rules;
    _changes.add(childId);
  }

  Future<void> dispose() => _changes.close();
}
