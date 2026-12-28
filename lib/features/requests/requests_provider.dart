import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/child_profile.dart';
import '../../data/models/child_request.dart';
import '../../data/repositories/child_repository.dart';
import '../../data/repositories/request_repository.dart';

/// Một yêu cầu đang chờ kèm hồ sơ của con đã gửi nó.
typedef PendingRequest = ({ChildRequest request, ChildProfile child});

/// Yêu cầu đang chờ của mọi con của một phụ huynh (FR-11, FR-12; người phụ
/// trách: Hợp).
///
/// Nghe danh sách con, rồi với mỗi con đã liên kết máy nghe các yêu cầu đang chờ
/// của con đó; con được liên kết hay bị xóa thì tự mở hoặc đóng luồng tương ứng.
class RequestsProvider extends ChangeNotifier {
  RequestsProvider({
    required ChildRepository children,
    required this._requests,
    required String parentUid,
  }) {
    _childrenSub = children
        .watchChildren(parentUid)
        .listen(_onChildren, onError: _onError);
  }

  final RequestRepository _requests;
  late final StreamSubscription<List<ChildProfile>> _childrenSub;

  final _profiles = <String, ChildProfile>{};
  final _subs = <String, StreamSubscription<List<ChildRequest>>>{};
  final _pending = <String, List<ChildRequest>>{};
  final _busy = <String>{};
  final _arrivals = StreamController<PendingRequest>.broadcast();

  bool _isLoading = true;
  String? _errorMessage;
  bool _disposed = false;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Mọi yêu cầu đang chờ, mới nhất trước.
  List<PendingRequest> get pending {
    final list = [
      for (final entry in _pending.entries)
        if (_profiles[entry.key] case final child?)
          for (final request in entry.value) (request: request, child: child),
    ];
    list.sort((a, b) => compareNewestFirst(a.request, b.request));
    return list;
  }

  int get count => _pending.values.fold(0, (sum, list) => sum + list.length);

  /// Phát mỗi yêu cầu MỚI tới sau khi đã tải xong danh sách ban đầu, để
  /// dashboard báo ngay cho phụ huynh.
  Stream<PendingRequest> get arrivals => _arrivals.stream;

  /// Đang duyệt hoặc từ chối yêu cầu này (để khóa nút).
  bool isBusy(String requestId) => _busy.contains(requestId);

  Future<bool> approve(ChildRequest request) =>
      _resolve(request, () => _requests.approve(request));

  Future<bool> deny(ChildRequest request) =>
      _resolve(request, () => _requests.deny(request));

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> _resolve(
    ChildRequest request,
    Future<void> Function() action,
  ) async {
    if (!_busy.add(request.id)) return false;
    _errorMessage = null;
    notifyListeners();
    try {
      await action();
      return true;
    } on RequestAlreadyHandled {
      _errorMessage = 'Yêu cầu này đã được xử lý trước đó.';
      return false;
    } catch (e) {
      debugPrint('Không xử lý được yêu cầu ${request.id}: $e');
      _errorMessage = 'Không lưu được. Kiểm tra mạng rồi thử lại.';
      return false;
    } finally {
      _busy.remove(request.id);
      if (!_disposed) notifyListeners();
    }
  }

  void _onChildren(List<ChildProfile> children) {
    // Chỉ nghe con đã liên kết máy: chưa có máy thì không ai gửi yêu cầu. Hồ sơ
    // vừa thêm còn hiện ra trước khi server lưu xong; nghe lúc đó Security
    // Rules từ chối và luồng tắt hẳn, về sau không nhận được yêu cầu nào.
    final ids = {
      for (final c in children)
        if (c.isPaired) c.id,
    };
    _profiles
      ..clear()
      ..addEntries(children.map((c) => MapEntry(c.id, c)));

    for (final gone in _subs.keys.where((id) => !ids.contains(id)).toList()) {
      _subs.remove(gone)?.cancel();
      _pending.remove(gone);
    }
    for (final id in ids.where((id) => !_subs.containsKey(id))) {
      var first = true;
      _subs[id] = _requests.watchPending(id).listen((list) {
        _onPending(id, list, announce: !first);
        first = false;
      }, onError: _onError);
    }
    _isLoading = false;
    notifyListeners();
  }

  void _onPending(
    String childId,
    List<ChildRequest> list, {
    required bool announce,
  }) {
    final before = {for (final r in _pending[childId] ?? const []) r.id};
    _pending[childId] = list;
    final child = _profiles[childId];
    if (announce && child != null) {
      for (final request in list.where((r) => !before.contains(r.id))) {
        _arrivals.add((request: request, child: child));
      }
    }
    notifyListeners();
  }

  void _onError(Object error) {
    debugPrint('RequestsProvider lỗi: $error');
    _isLoading = false;
    _errorMessage = 'Không tải được yêu cầu. Kiểm tra mạng rồi thử lại.';
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _childrenSub.cancel();
    for (final sub in _subs.values) {
      sub.cancel();
    }
    _arrivals.close();
    super.dispose();
  }
}
