import 'dart:async';

import '../models/pair_code.dart';

/// Liên kết máy con bằng mã QR (FR-03; người phụ trách: Hợp).
///
/// Luồng (docs/02-architecture.md §4.1):
/// 1. Phụ huynh [createCode] rồi hiện QR, [watchCode] chờ máy con quét.
/// 2. Máy con đăng nhập ẩn danh, [claimCode] ghi `deviceUid` của nó vào mã.
/// 3. Phụ huynh thấy mã đã có `deviceUid` thì [completePairing]: gán máy vào
///    hồ sơ con và xóa mã.
/// 4. Máy con thấy mã bị xóa thì kiểm tra [isPairedWith] để biết thành công.
abstract interface class PairingRepository {
  Future<PairCode> createCode({
    required String parentUid,
    required String childId,
  });

  /// Phát `null` khi mã không còn (đã liên kết xong hoặc bị hủy).
  Stream<PairCode?> watchCode(String code);

  /// Gán máy đã quét vào `children/{childId}` và xóa mã.
  Future<void> completePairing(PairCode code);

  Future<void> deleteCode(String code);

  /// Máy con nhận mã. Ném [PairingFailure] nếu mã sai, hết hạn hoặc đã dùng.
  Future<PairCode> claimCode({
    required String code,
    required String deviceUid,
    required String deviceName,
  });

  /// `true` khi hồ sơ con đã gán đúng máy [deviceUid].
  Future<bool> isPairedWith({
    required String childId,
    required String deviceUid,
  });
}

enum PairingError { notFound, expired, alreadyUsed }

class PairingFailure implements Exception {
  const PairingFailure(this.error);

  final PairingError error;

  @override
  String toString() => 'PairingFailure(${error.name})';
}

/// Bản giả trong bộ nhớ, dùng trong test. [onComplete] cho test gắn hành vi
/// "gán máy vào hồ sơ con" (ví dụ gọi `FakeChildRepository.markPaired`).
class FakePairingRepository implements PairingRepository {
  FakePairingRepository({DateTime Function()? clock, this.onComplete})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final void Function(PairCode code)? onComplete;

  final _codes = <String, PairCode>{};
  final _paired = <String, String>{}; // childId → deviceUid
  final _changes = StreamController<String>.broadcast();
  int _next = 0;

  PairCode? codeOf(String code) => _codes[code];

  @override
  Future<PairCode> createCode({
    required String parentUid,
    required String childId,
  }) async {
    // Mã cố định theo thứ tự cho test dễ đoán: AAAAA2, AAAAA3...
    final code = 'AAAAA${'23456789'[_next++ % 8]}';
    final pair = PairCode(
      code: code,
      parentUid: parentUid,
      childId: childId,
      expiresAt: _clock().add(PairCode.lifetime),
    );
    _codes[code] = pair;
    _changes.add(code);
    return pair;
  }

  @override
  Stream<PairCode?> watchCode(String code) {
    StreamSubscription<String>? forward;
    late final StreamController<PairCode?> controller;
    controller = StreamController<PairCode?>(
      onListen: () {
        controller.add(_codes[code]);
        forward = _changes.stream
            .where((c) => c == code)
            .listen((_) => controller.add(_codes[code]));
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
  Future<void> completePairing(PairCode code) async {
    final deviceUid = code.deviceUid;
    if (deviceUid == null) throw StateError('Mã chưa được quét');
    _paired[code.childId] = deviceUid;
    onComplete?.call(code);
    await deleteCode(code.code);
  }

  @override
  Future<void> deleteCode(String code) async {
    if (_codes.remove(code) != null) _changes.add(code);
  }

  @override
  Future<PairCode> claimCode({
    required String code,
    required String deviceUid,
    required String deviceName,
  }) async {
    final pair = _codes[code];
    if (pair == null) throw const PairingFailure(PairingError.notFound);
    if (pair.isExpired(_clock())) {
      throw const PairingFailure(PairingError.expired);
    }
    if (pair.isClaimed) throw const PairingFailure(PairingError.alreadyUsed);
    final claimed = pair.copyWith(deviceUid: deviceUid, deviceName: deviceName);
    _codes[code] = claimed;
    _changes.add(code);
    return claimed;
  }

  @override
  Future<bool> isPairedWith({
    required String childId,
    required String deviceUid,
  }) async => _paired[childId] == deviceUid;

  Future<void> dispose() => _changes.close();
}
