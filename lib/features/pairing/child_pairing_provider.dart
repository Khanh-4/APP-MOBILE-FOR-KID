import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/local/device_store.dart';
import '../../data/models/pair_code.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/pairing_repository.dart';
import '../auth/auth_state_provider.dart';

enum ChildPairingStatus { idle, connecting, waitingParent, paired, failed }

/// Phía máy con của liên kết QR (màn 13, FR-03; người phụ trách: Hợp).
///
/// Nhận mã (quét hoặc gõ tay) → đăng nhập ẩn danh → ghi uid máy vào mã →
/// chờ phụ huynh xác nhận → lưu childId trên máy rồi gọi [onPaired].
class ChildPairingProvider extends ChangeNotifier {
  ChildPairingProvider({
    required this._auth,
    required this._pairing,
    required this._store,
    required this._deviceName,
    this.onPaired,
  });

  final AuthRepository _auth;
  final PairingRepository _pairing;
  final DeviceStore _store;

  /// Tên máy ghi lên hồ sơ con (ví dụ "Samsung SM-A155F").
  final Future<String> Function() _deviceName;
  final void Function(String childId)? onPaired;

  ChildPairingStatus _status = ChildPairingStatus.idle;
  String? _errorMessage;
  StreamSubscription<PairCode?>? _subscription;
  Timer? _expiry;
  bool _disposed = false;

  ChildPairingStatus get status => _status;
  String? get errorMessage => _errorMessage;
  bool get isBusy =>
      _status == ChildPairingStatus.connecting ||
      _status == ChildPairingStatus.waitingParent;

  /// [raw]: nội dung QR hoặc mã con gõ. Bỏ qua khi đang xử lý mã khác (máy
  /// quét có thể báo cùng một mã nhiều lần).
  Future<void> submit(String raw) async {
    if (isBusy || _status == ChildPairingStatus.paired) return;
    final code = PairCode.parse(raw);
    if (code == null) {
      _fail('Mã không hợp lệ. Mã gồm 6 chữ và số trên máy của bố mẹ.');
      return;
    }

    _set(ChildPairingStatus.connecting);
    try {
      final deviceUid = await _auth.signInAsDevice();
      final claimed = await _pairing.claimCode(
        code: code,
        deviceUid: deviceUid,
        deviceName: await _deviceName(),
      );
      _set(ChildPairingStatus.waitingParent);

      // Phụ huynh xác nhận xong thì xóa mã; khi đó kiểm tra đã được gán chưa.
      _subscription = _pairing.watchCode(code).listen((pair) {
        if (pair == null) _checkPaired(claimed.childId, deviceUid);
      }, onError: (Object e) => _checkPaired(claimed.childId, deviceUid));
      final left = claimed.expiresAt.difference(DateTime.now());
      _expiry = Timer(left.isNegative ? Duration.zero : left, () {
        if (_status == ChildPairingStatus.waitingParent) {
          _fail('Hết thời gian chờ. Nhờ bố mẹ tạo mã mới rồi quét lại.');
        }
      });
    } on PairingFailure catch (e) {
      _fail(switch (e.error) {
        PairingError.notFound => 'Không tìm thấy mã này. Kiểm tra lại mã.',
        PairingError.expired => 'Mã đã hết hạn. Nhờ bố mẹ tạo mã mới.',
        PairingError.alreadyUsed => 'Mã này đã được máy khác dùng.',
      });
    } on AuthFailure catch (e) {
      _fail(AuthStateProvider.messageFor(e.code));
    } catch (e) {
      debugPrint('Liên kết từ máy con lỗi: $e');
      _fail('Không kết nối được. Kiểm tra mạng rồi thử lại.');
    }
  }

  Future<void> _checkPaired(String childId, String deviceUid) async {
    if (_status != ChildPairingStatus.waitingParent) return;
    try {
      final ok = await _pairing.isPairedWith(
        childId: childId,
        deviceUid: deviceUid,
      );
      if (!ok) {
        _fail('Bố mẹ đã hủy mã. Nhờ bố mẹ tạo mã mới rồi quét lại.');
        return;
      }
      await _store.savePairedChildId(childId);
      _cleanUp();
      _set(ChildPairingStatus.paired);
      onPaired?.call(childId);
    } catch (e) {
      debugPrint('Kiểm tra liên kết lỗi: $e');
      _fail('Không kết nối được. Kiểm tra mạng rồi thử lại.');
    }
  }

  /// Quay lại màn quét sau khi báo lỗi.
  void reset() {
    if (_status != ChildPairingStatus.failed) return;
    _set(ChildPairingStatus.idle);
  }

  void _fail(String message) {
    _cleanUp();
    _errorMessage = message;
    _status = ChildPairingStatus.failed;
    if (!_disposed) notifyListeners();
  }

  void _set(ChildPairingStatus status) {
    _status = status;
    _errorMessage = null;
    if (!_disposed) notifyListeners();
  }

  void _cleanUp() {
    _expiry?.cancel();
    _expiry = null;
    unawaited(_subscription?.cancel());
    _subscription = null;
  }

  @override
  void dispose() {
    _disposed = true;
    _cleanUp();
    super.dispose();
  }
}
