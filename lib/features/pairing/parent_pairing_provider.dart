import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/models/child_profile.dart';
import '../../data/models/pair_code.dart';
import '../../data/repositories/pairing_repository.dart';

enum ParentPairingStatus {
  creating,
  waiting,
  completing,
  paired,
  expired,
  failed,
}

/// Phía phụ huynh của liên kết QR (FR-03; người phụ trách: Hợp).
///
/// Tạo mã, đếm ngược 10 phút, nghe Firestore: máy con quét xong thì gán máy
/// vào hồ sơ con. Đóng màn hình trước khi xong thì mã bị xóa.
class ParentPairingProvider extends ChangeNotifier {
  ParentPairingProvider({
    required this._repository,
    required this.child,
    required this._parentUid,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final PairingRepository _repository;
  final ChildProfile child;
  final String _parentUid;
  final DateTime Function() _clock;

  ParentPairingStatus _status = ParentPairingStatus.creating;
  PairCode? _code;
  ChildProfile? _pairedChild;
  String? _errorMessage;
  StreamSubscription<PairCode?>? _subscription;
  Timer? _ticker;
  bool _disposed = false;

  ParentPairingStatus get status => _status;
  PairCode? get code => _code;

  /// Hồ sơ con kèm máy vừa liên kết; `null` khi chưa xong.
  ChildProfile? get pairedChild => _pairedChild;
  String? get pairedDeviceName => _pairedChild?.deviceName;
  String? get errorMessage => _errorMessage;

  /// Thời gian còn lại của mã (không âm).
  Duration get timeLeft {
    final code = _code;
    if (code == null) return Duration.zero;
    final left = code.expiresAt.difference(_clock());
    return left.isNegative ? Duration.zero : left;
  }

  /// Tạo mã mới (gọi lần đầu và khi bấm "Tạo mã mới").
  Future<void> start() async {
    await _stop(deleteCode: true);
    _setStatus(ParentPairingStatus.creating);
    try {
      final code = await _repository.createCode(
        parentUid: _parentUid,
        childId: child.id,
      );
      if (_disposed) {
        unawaited(_repository.deleteCode(code.code).catchError((_) {}));
        return;
      }
      _code = code;
      _subscription = _repository
          .watchCode(code.code)
          .listen(_onCode, onError: (Object e) => _fail('watchCode', e));
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _setStatus(ParentPairingStatus.waiting);
    } catch (e) {
      _fail('createCode', e);
    }
  }

  Future<void> _onCode(PairCode? code) async {
    if (code == null || !code.isClaimed) return;
    if (_status != ParentPairingStatus.waiting) return;
    _setStatus(ParentPairingStatus.completing);
    try {
      await _repository.completePairing(code);
      _pairedChild = child.copyWith(
        deviceUid: code.deviceUid,
        deviceName: code.deviceName,
      );
      await _stop(deleteCode: false);
      _setStatus(ParentPairingStatus.paired);
    } catch (e) {
      _fail('completePairing', e);
    }
  }

  void _tick() {
    if (_status == ParentPairingStatus.waiting && timeLeft == Duration.zero) {
      _setStatus(ParentPairingStatus.expired);
      unawaited(_stop(deleteCode: true));
      return;
    }
    if (!_disposed) notifyListeners();
  }

  void _fail(String step, Object error) {
    debugPrint('Liên kết QR lỗi ở $step: $error');
    _errorMessage = 'Không liên kết được. Kiểm tra mạng rồi tạo mã mới.';
    _setStatus(ParentPairingStatus.failed);
    unawaited(_stop(deleteCode: true));
  }

  Future<void> _stop({required bool deleteCode}) async {
    _ticker?.cancel();
    _ticker = null;
    // Không cần chờ hủy xong: sau dòng này không còn nhận sự kiện mới.
    unawaited(_subscription?.cancel());
    _subscription = null;
    final code = _code;
    if (deleteCode && code != null) {
      _code = null;
      try {
        await _repository.deleteCode(code.code);
      } catch (e) {
        debugPrint('Không xóa được mã ${code.code}: $e');
      }
    }
  }

  void _setStatus(ParentPairingStatus status) {
    _status = status;
    if (status != ParentPairingStatus.failed) _errorMessage = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    // Chưa liên kết xong mà đóng màn: xóa mã để không ai dùng lại được.
    unawaited(_stop(deleteCode: _status != ParentPairingStatus.paired));
    super.dispose();
  }
}
