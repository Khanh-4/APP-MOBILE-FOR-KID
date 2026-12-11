import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/child_profile.dart';
import '../../data/repositories/child_repository.dart';

/// Trạng thái danh sách con cho dashboard phụ huynh (FR-06, FR-10).
///
/// Mẫu chung cho cả nhóm: Provider nghe Stream từ repository, giữ trạng thái
/// loading/error, và gọi `notifyListeners()` khi có thay đổi.
class ChildrenProvider extends ChangeNotifier {
  ChildrenProvider({required this._repository, required String parentUid}) {
    _subscription = _repository
        .watchChildren(parentUid)
        .listen(_onData, onError: _onError);
  }

  final ChildRepository _repository;
  late final StreamSubscription<List<ChildProfile>> _subscription;

  List<ChildProfile> _children = const [];
  bool _isLoading = true;
  String? _errorMessage;

  List<ChildProfile> get children => _children;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> togglePause(ChildProfile child) async {
    try {
      await _repository.setPaused(childId: child.id, paused: !child.paused);
    } catch (e) {
      debugPrint('togglePause(${child.id}) thất bại: $e');
      _errorMessage = 'Không đổi được trạng thái tạm dừng. Thử lại sau.';
      notifyListeners();
    }
  }

  void _onData(List<ChildProfile> children) {
    _children = children;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }

  void _onError(Object error) {
    debugPrint('watchChildren lỗi: $error');
    _isLoading = false;
    _errorMessage = 'Không tải được danh sách con.';
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
