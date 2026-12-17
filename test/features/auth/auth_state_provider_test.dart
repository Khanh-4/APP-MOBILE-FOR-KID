import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/app_user.dart';
import 'package:kidtime/data/repositories/auth_repository.dart';
import 'package:kidtime/data/repositories/fake_auth_repository.dart';
import 'package:kidtime/features/auth/auth_state_provider.dart';
import 'package:mocktail/mocktail.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  late FakeAuthRepository repo;
  late AuthStateProvider provider;

  setUp(() {
    repo = FakeAuthRepository();
    provider = AuthStateProvider(repository: repo);
  });

  tearDown(() async {
    provider.dispose();
    await repo.dispose();
  });

  test('is initializing until the first auth state arrives', () async {
    final fresh = AuthStateProvider(repository: repo);
    expect(fresh.isInitializing, isTrue);
    await pumpEventQueue();

    expect(fresh.isInitializing, isFalse);
    expect(fresh.user, isNull);
    fresh.dispose();
  });

  test('restores a session that already exists', () async {
    const saved = AppUser(uid: 'u1', email: 'me@kid.vn', displayName: 'Mẹ');
    final signedIn = FakeAuthRepository(signedIn: saved);
    final restored = AuthStateProvider(repository: signedIn);
    await pumpEventQueue();

    expect(restored.user, saved);
    restored.dispose();
    await signedIn.dispose();
  });

  test('register signs the new parent in with their name', () async {
    final ok = await provider.register(
      displayName: ' Mẹ An ',
      email: 'Me.An@Kid.vn',
      password: 'secret1',
    );
    await pumpEventQueue();

    expect(ok, isTrue);
    expect(provider.user?.email, 'me.an@kid.vn');
    expect(provider.user?.displayName, 'Mẹ An');
    expect(provider.errorMessage, isNull);
  });

  test('sign out then sign in again with the same account', () async {
    await provider.register(
      displayName: 'Bố',
      email: 'bo@kid.vn',
      password: 'secret1',
    );
    await provider.signOut();
    await pumpEventQueue();
    expect(provider.user, isNull);

    final ok = await provider.signIn(email: 'bo@kid.vn', password: 'secret1');
    await pumpEventQueue();

    expect(ok, isTrue);
    expect(provider.user?.email, 'bo@kid.vn');
  });

  test('wrong password shows a Vietnamese message', () async {
    await provider.register(
      displayName: 'Bố',
      email: 'bo@kid.vn',
      password: 'secret1',
    );
    await provider.signOut();

    final ok = await provider.signIn(email: 'bo@kid.vn', password: 'nope00');

    expect(ok, isFalse);
    expect(
      provider.errorMessage,
      AuthStateProvider.messageFor(AuthErrorCode.wrongCredentials),
    );
    expect(provider.isSubmitting, isFalse);
  });

  test('registering an email twice reports it is in use', () async {
    await provider.register(
      displayName: 'Bố',
      email: 'bo@kid.vn',
      password: 'secret1',
    );
    await provider.signOut();

    final ok = await provider.register(
      displayName: 'Bố 2',
      email: 'bo@kid.vn',
      password: 'secret2',
    );

    expect(ok, isFalse);
    expect(
      provider.errorMessage,
      AuthStateProvider.messageFor(AuthErrorCode.emailInUse),
    );
  });

  test('password reset is sent to the given email', () async {
    final ok = await provider.sendPasswordReset('me@kid.vn');

    expect(ok, isTrue);
    expect(repo.sentPasswordResets, ['me@kid.vn']);
  });

  test('network failure is reported and clearError removes it', () async {
    repo.nextError = AuthErrorCode.network;

    final ok = await provider.signIn(email: 'bo@kid.vn', password: 'secret1');
    expect(ok, isFalse);
    expect(
      provider.errorMessage,
      AuthStateProvider.messageFor(AuthErrorCode.network),
    );

    provider.clearError();
    expect(provider.errorMessage, isNull);
  });

  test('unexpected exceptions become a generic message', () async {
    final mock = _MockAuthRepository();
    when(mock.authStateChanges).thenAnswer((_) => Stream.value(null));
    when(
      () => mock.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenThrow(StateError('boom'));
    final p = AuthStateProvider(repository: mock);

    final ok = await p.signIn(email: 'a@b.vn', password: 'secret1');

    expect(ok, isFalse);
    expect(p.errorMessage, AuthStateProvider.messageFor(AuthErrorCode.unknown));
    p.dispose();
  });

  test('every error code has a message', () {
    for (final code in AuthErrorCode.values) {
      expect(AuthStateProvider.messageFor(code), isNotEmpty);
    }
  });
}
