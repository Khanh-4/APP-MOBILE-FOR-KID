import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/auth/auth_validators.dart';

void main() {
  test('email must be present and well formed', () {
    expect(AuthValidators.email(''), isNotNull);
    expect(AuthValidators.email('   '), isNotNull);
    expect(AuthValidators.email('an'), isNotNull);
    expect(AuthValidators.email('an@mail'), isNotNull);
    expect(AuthValidators.email(' an@mail.com '), isNull);
  });

  test('password needs at least 6 characters', () {
    expect(AuthValidators.password(''), isNotNull);
    expect(AuthValidators.password('12345'), isNotNull);
    expect(AuthValidators.password('123456'), isNull);
  });

  test('display name cannot be blank', () {
    expect(AuthValidators.displayName(null), isNotNull);
    expect(AuthValidators.displayName('  '), isNotNull);
    expect(AuthValidators.displayName('Mẹ An'), isNull);
  });

  test('confirmation must match the password', () {
    expect(AuthValidators.confirmPassword('abc123', 'abc124'), isNotNull);
    expect(AuthValidators.confirmPassword('abc123', 'abc123'), isNull);
  });
}
