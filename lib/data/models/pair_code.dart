import 'dart:math';

import 'package:flutter/foundation.dart';

/// Mã liên kết máy con (FR-03), document `pairCodes/{code}`
/// (docs/04-data-model.md). Sống [lifetime] rồi hết hạn.
@immutable
class PairCode {
  const PairCode({
    required this.code,
    required this.parentUid,
    required this.childId,
    required this.expiresAt,
    this.deviceUid,
    this.deviceName,
  });

  static const lifetime = Duration(minutes: 10);
  static const length = 6;

  /// Bỏ các ký tự dễ nhầm khi gõ tay (0/O, 1/I/L).
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const _qrPrefix = 'kidtime:pair:';

  final String code;
  final String parentUid;
  final String childId;
  final DateTime expiresAt;

  /// Máy con ghi vào khi quét mã; null khi chưa có máy nào quét.
  final String? deviceUid;
  final String? deviceName;

  bool get isClaimed => deviceUid != null;
  bool isExpired(DateTime now) => !now.isBefore(expiresAt);

  /// Nội dung mã QR.
  String get qrData => '$_qrPrefix$code';

  static String generate([Random? random]) {
    final rng = random ?? Random.secure();
    return String.fromCharCodes([
      for (var i = 0; i < length; i++)
        _alphabet.codeUnitAt(rng.nextInt(_alphabet.length)),
    ]);
  }

  /// Lấy mã từ nội dung QR hoặc từ chữ con gõ tay; `null` nếu không hợp lệ.
  static String? parse(String raw) {
    var text = raw.trim();
    if (text.toLowerCase().startsWith(_qrPrefix)) {
      text = text.substring(_qrPrefix.length);
    }
    text = text.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    if (text.length != length) return null;
    for (final unit in text.codeUnits) {
      if (!_alphabet.codeUnits.contains(unit)) return null;
    }
    return text;
  }

  PairCode copyWith({String? deviceUid, String? deviceName}) => PairCode(
    code: code,
    parentUid: parentUid,
    childId: childId,
    expiresAt: expiresAt,
    deviceUid: deviceUid ?? this.deviceUid,
    deviceName: deviceName ?? this.deviceName,
  );

  @override
  bool operator ==(Object other) =>
      other is PairCode &&
      other.code == code &&
      other.parentUid == parentUid &&
      other.childId == childId &&
      other.expiresAt == expiresAt &&
      other.deviceUid == deviceUid &&
      other.deviceName == deviceName;

  @override
  int get hashCode =>
      Object.hash(code, parentUid, childId, expiresAt, deviceUid, deviceName);
}
