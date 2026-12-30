import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:cryptography/helpers.dart';
import 'package:flutter/foundation.dart';

class PinVerifier {
  static const _version = 'pbkdf2-sha256-v1';
  static const _saltLength = 16;
  static const _digestLength = 32;

  static Future<String> create(String pin) async {
    final random = Random.secure();
    final salt = List.generate(_saltLength, (_) => random.nextInt(256));
    final digest = await compute(_derive, (pin, salt));
    return [
      _version,
      base64Url.encode(salt),
      base64Url.encode(digest),
    ].join(':');
  }

  static Future<bool> matches(String pin, String verifier) async {
    if (verifier.startsWith(r'v1$')) {
      return compute(_matchesLegacy, (pin, verifier));
    }
    final parts = verifier.split(':');
    if (parts.length != 3 || parts.first != _version) {
      throw const FormatException('Unsupported PIN verifier');
    }
    final salt = base64Url.decode(parts[1]);
    final expected = base64Url.decode(parts[2]);
    if (salt.length != _saltLength || expected.length != _digestLength) {
      throw const FormatException('Invalid PIN verifier');
    }
    final digest = await compute(_derive, (pin, salt));
    return constantTimeBytesEquality.equals(expected, digest);
  }

  static Future<List<int>> _derive((String, List<int>) input) async {
    final key = await Pbkdf2.hmacSha256(
      iterations: 600000,
      bits: 256,
    ).deriveKeyFromPassword(password: input.$1, nonce: input.$2);
    return key.extractBytes();
  }

  // Accept verifiers from the earlier Firestore build. New PINs, including
  // changes verified with the older format, always use PBKDF2.
  static bool _matchesLegacy((String, String) input) {
    final parts = input.$2.split(r'$');
    final hex = RegExp(r'^[0-9a-fA-F]+$');
    if (parts.length != 4 ||
        parts[2].length != _saltLength * 2 ||
        parts[3].length != _digestLength * 2 ||
        !hex.hasMatch(parts[2]) ||
        !hex.hasMatch(parts[3])) {
      throw const FormatException('Invalid legacy PIN verifier');
    }
    final rounds = int.tryParse(parts[1]);
    if (rounds == null || rounds < 1 || rounds > 100000) {
      throw const FormatException('Invalid legacy PIN verifier');
    }
    final pin = utf8.encode(input.$1);
    final salt = _hexBytes(parts[2]);
    const sha = DartSha256();
    var state = sha.hashSync([...salt, ...pin]).bytes;
    for (var i = 1; i < rounds; i++) {
      state = sha.hashSync([...salt, ...state, ...pin]).bytes;
    }
    return constantTimeBytesEquality.equals(_hexBytes(parts[3]), state);
  }

  static List<int> _hexBytes(String value) => [
    for (var index = 0; index < value.length; index += 2)
      int.parse(value.substring(index, index + 2), radix: 16),
  ];
}
