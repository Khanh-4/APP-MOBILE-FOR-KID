import 'package:flutter/foundation.dart';

import '../../data/models/child_profile.dart';
import '../../data/repositories/child_repository.dart';

/// Tạo hồ sơ con mới (FR-03, bước đầu của liên kết; người phụ trách: Hợp).
class AddChildProvider extends ChangeNotifier {
  AddChildProvider({required this._repository, required this._parentUid});

  final ChildRepository _repository;
  final String _parentUid;

  bool _isSaving = false;
  String? _errorMessage;

  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;

  /// Trả về hồ sơ vừa tạo, hoặc `null` khi lỗi (xem [errorMessage]).
  Future<ChildProfile?> add({
    required String name,
    required int birthYear,
    String? avatar,
  }) async {
    if (_isSaving) return null;
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return await _repository.addChild(
        parentUid: _parentUid,
        name: name,
        birthYear: birthYear,
        avatar: avatar,
      );
    } catch (e) {
      debugPrint('addChild thất bại: $e');
      _errorMessage =
          'Không lưu được hồ sơ của con. Kiểm tra mạng rồi thử lại.';
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
