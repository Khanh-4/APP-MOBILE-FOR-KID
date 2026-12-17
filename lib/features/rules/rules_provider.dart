import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/child_rules.dart';
import '../../data/repositories/rules_repository.dart';

/// Màn đặt luật của một con (FR-07, FR-08; người phụ trách: Hợp).
///
/// Giữ hai bản: [saved] là bản trên Firestore, [draft] là bản phụ huynh đang
/// sửa. Chỉ khi bấm Lưu thì [draft] mới được ghi lên, máy con nhận realtime.
class RulesProvider extends ChangeNotifier {
  RulesProvider({required this._repository, required this.childId}) {
    _subscription = _repository
        .watchRules(childId)
        .listen(_onRules, onError: _onError);
  }

  final RulesRepository _repository;
  final String childId;
  late final StreamSubscription<ChildRules> _subscription;

  ChildRules _saved = ChildRules.empty;
  ChildRules _draft = ChildRules.empty;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;

  ChildRules get saved => _saved;
  ChildRules get draft => _draft;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  bool get isDirty => _draft != _saved;

  // ---- Giới hạn tổng theo ngày (FR-07) ----

  /// [minutes] null là bỏ giới hạn ngày đó. [weekday]: 1 = thứ Hai ... 7.
  void setDailyLimit(int weekday, int? minutes) {
    final daily = {..._draft.dailyLimitMin};
    if (minutes == null) {
      daily.remove(weekday);
    } else {
      daily[weekday] = minutes;
    }
    _update(_draft.copyWith(dailyLimitMin: daily));
  }

  void setDailyLimitForAllDays(int? minutes) {
    _update(
      _draft.copyWith(
        dailyLimitMin: minutes == null
            ? {}
            : {for (var d = 1; d <= 7; d++) d: minutes},
      ),
    );
  }

  // ---- Giới hạn theo app và chặn app (FR-07) ----

  void setAppLimit(String packageName, String appName, int minutes) {
    _update(
      _draft.copyWith(
        appLimits: {..._draft.appLimits, packageName: minutes},
        appNames: {..._draft.appNames, packageName: appName},
      ),
    );
  }

  void removeAppLimit(String packageName) {
    _update(
      _draft.copyWith(
        appLimits: {..._draft.appLimits}..remove(packageName),
        appNames: _namesWithout(packageName, keepIfBlocked: true),
      ),
    );
  }

  void blockApp(String packageName, String appName) {
    _update(
      _draft.copyWith(
        blockedApps: {..._draft.blockedApps, packageName},
        appNames: {..._draft.appNames, packageName: appName},
      ),
    );
  }

  void unblockApp(String packageName) {
    _update(
      _draft.copyWith(
        blockedApps: {..._draft.blockedApps}..remove(packageName),
        appNames: _namesWithout(packageName, keepIfLimited: true),
      ),
    );
  }

  // ---- Khung giờ cấm (FR-08) ----

  void addSchedule(RuleSchedule schedule) {
    _update(_draft.copyWith(schedules: [..._draft.schedules, schedule]));
  }

  void updateSchedule(int index, RuleSchedule schedule) {
    final list = [..._draft.schedules];
    list[index] = schedule;
    _update(_draft.copyWith(schedules: list));
  }

  void removeSchedule(int index) {
    _update(_draft.copyWith(schedules: [..._draft.schedules]..removeAt(index)));
  }

  /// Bỏ các thay đổi chưa lưu.
  void discard() => _update(_saved);

  /// Ghi [draft] lên Firestore. Trả về `true` khi thành công.
  Future<bool> save() async {
    if (_isSaving) return false;
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _repository.saveRules(childId, _draft);
      // Coi như đã lưu ngay, không đợi snapshot về (máy có thể đang offline:
      // Firestore tự gửi khi có mạng).
      _saved = _draft;
      return true;
    } catch (e) {
      debugPrint('saveRules($childId) thất bại: $e');
      _errorMessage = 'Không lưu được luật. Kiểm tra mạng rồi thử lại.';
      return false;
    } finally {
      _isSaving = false;
      if (!_disposed) notifyListeners();
    }
  }

  Map<String, String> _namesWithout(
    String packageName, {
    bool keepIfBlocked = false,
    bool keepIfLimited = false,
  }) {
    final stillUsed =
        (keepIfBlocked && _draft.blockedApps.contains(packageName)) ||
        (keepIfLimited && _draft.appLimits.containsKey(packageName));
    if (stillUsed) return _draft.appNames;
    return {..._draft.appNames}..remove(packageName);
  }

  void _update(ChildRules rules) {
    _draft = rules;
    _errorMessage = null;
    notifyListeners();
  }

  void _onRules(ChildRules rules) {
    // Đang sửa dở thì không ghi đè bản nháp của phụ huynh.
    if (!isDirty) _draft = rules;
    _saved = rules;
    _isLoading = false;
    notifyListeners();
  }

  void _onError(Object error) {
    debugPrint('watchRules($childId) lỗi: $error');
    _isLoading = false;
    _errorMessage = 'Không tải được luật của con.';
    notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
