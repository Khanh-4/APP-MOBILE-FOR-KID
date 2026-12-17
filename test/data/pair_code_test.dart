import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/pair_code.dart';

void main() {
  test('generated codes are 6 characters that parse back', () {
    final rng = Random(42);
    for (var i = 0; i < 200; i++) {
      final code = PairCode.generate(rng);
      expect(code, hasLength(PairCode.length));
      expect(PairCode.parse(code), code);
    }
  });

  test('parse accepts QR content and loosely typed codes', () {
    expect(PairCode.parse('kidtime:pair:ABC234'), 'ABC234');
    expect(PairCode.parse(' abc 234 '), 'ABC234');
    expect(PairCode.parse('abc-234'), 'ABC234');
  });

  test('parse rejects wrong length and confusable characters', () {
    expect(PairCode.parse(''), isNull);
    expect(PairCode.parse('ABC23'), isNull);
    expect(PairCode.parse('ABC2345'), isNull);
    expect(PairCode.parse('ABC0O1'), isNull);
    expect(PairCode.parse('https://example.com'), isNull);
  });

  test('qrData round-trips through parse', () {
    final code = PairCode(
      code: 'XYZ789',
      parentUid: 'p',
      childId: 'c',
      expiresAt: DateTime(2026),
    );
    expect(PairCode.parse(code.qrData), 'XYZ789');
  });

  test('expires exactly at expiresAt', () {
    final code = PairCode(
      code: 'XYZ789',
      parentUid: 'p',
      childId: 'c',
      expiresAt: DateTime(2026, 1, 1, 10),
    );
    expect(code.isExpired(DateTime(2026, 1, 1, 9, 59)), isFalse);
    expect(code.isExpired(DateTime(2026, 1, 1, 10)), isTrue);
  });
}
