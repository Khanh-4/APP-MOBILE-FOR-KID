import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/local/device_store.dart';
import 'package:kidtime/data/repositories/auth_repository.dart';
import 'package:kidtime/data/repositories/fake_auth_repository.dart';
import 'package:kidtime/data/repositories/pairing_repository.dart';
import 'package:kidtime/features/pairing/child_pairing_provider.dart';

void main() {
  late FakeAuthRepository auth;
  late FakePairingRepository pairing;
  late MemoryDeviceStore store;
  late ChildPairingProvider provider;
  String? pairedId;

  setUp(() {
    auth = FakeAuthRepository();
    pairing = FakePairingRepository();
    store = MemoryDeviceStore();
    pairedId = null;
    provider = ChildPairingProvider(
      auth: auth,
      pairing: pairing,
      store: store,
      deviceName: () async => 'Samsung A15',
      onPaired: (id) => pairedId = id,
    );
  });

  tearDown(() async {
    provider.dispose();
    await pairing.dispose();
    await auth.dispose();
  });

  test('scanning a valid code pairs after the parent confirms', () async {
    final code = await pairing.createCode(parentUid: 'p1', childId: 'c1');

    await provider.submit(code.qrData);

    expect(provider.status, ChildPairingStatus.waitingParent);
    final claimed = pairing.codeOf(code.code)!;
    expect(claimed.deviceName, 'Samsung A15');
    expect(auth.currentUser?.isAnonymous, isTrue);
    expect(claimed.deviceUid, auth.currentUser?.uid);

    // Máy phụ huynh xác nhận.
    await pairing.completePairing(claimed);
    await pumpEventQueue();

    expect(provider.status, ChildPairingStatus.paired);
    expect(await store.pairedChildId(), 'c1');
    expect(pairedId, 'c1');
  });

  test('typing a malformed code fails without contacting Firebase', () async {
    await provider.submit('12');

    expect(provider.status, ChildPairingStatus.failed);
    expect(provider.errorMessage, contains('Mã không hợp lệ'));
    expect(auth.currentUser, isNull);
  });

  test('unknown code is reported, then reset allows another try', () async {
    await provider.submit('ZZZ999');

    expect(provider.status, ChildPairingStatus.failed);
    expect(provider.errorMessage, contains('Không tìm thấy'));

    provider.reset();
    expect(provider.status, ChildPairingStatus.idle);
    expect(provider.errorMessage, isNull);
  });

  test('a code the parent cancels does not pair', () async {
    final code = await pairing.createCode(parentUid: 'p1', childId: 'c1');
    await provider.submit(code.code);

    await pairing.deleteCode(code.code);
    await pumpEventQueue();

    expect(provider.status, ChildPairingStatus.failed);
    expect(await store.pairedChildId(), isNull);
    expect(pairedId, isNull);
  });

  test('anonymous sign-in failure shows the auth message', () async {
    final code = await pairing.createCode(parentUid: 'p1', childId: 'c1');
    auth.nextError = AuthErrorCode.notEnabled;

    await provider.submit(code.code);

    expect(provider.status, ChildPairingStatus.failed);
    expect(provider.errorMessage, contains('chưa được bật'));
  });

  test('ignores repeated scans while busy', () async {
    final code = await pairing.createCode(parentUid: 'p1', childId: 'c1');
    await provider.submit(code.code);

    await provider.submit(code.code);

    expect(provider.status, ChildPairingStatus.waitingParent);
  });
}
