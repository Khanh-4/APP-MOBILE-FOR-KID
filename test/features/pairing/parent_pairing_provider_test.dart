import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/pairing_repository.dart';
import 'package:kidtime/features/pairing/parent_pairing_provider.dart';

void main() {
  const child = ChildProfile(
    id: 'c1',
    parentUid: 'p1',
    name: 'Bé An',
    birthYear: 2016,
  );

  late DateTime now;
  late FakePairingRepository repo;
  late ParentPairingProvider provider;

  setUp(() {
    now = DateTime(2026, 12, 17, 9);
    repo = FakePairingRepository(clock: () => now);
    provider = ParentPairingProvider(
      repository: repo,
      child: child,
      parentUid: 'p1',
      clock: () => now,
    );
  });

  tearDown(() async {
    provider.dispose();
    await repo.dispose();
  });

  test('creates a code and waits for the child device', () async {
    await provider.start();

    expect(provider.status, ParentPairingStatus.waiting);
    expect(provider.code?.childId, 'c1');
    expect(provider.timeLeft, const Duration(minutes: 10));
  });

  test('completes pairing once the child device claims the code', () async {
    await provider.start();
    final code = provider.code!.code;

    await repo.claimCode(code: code, deviceUid: 'd1', deviceName: 'Samsung');
    await pumpEventQueue();

    expect(provider.status, ParentPairingStatus.paired);
    expect(provider.pairedDeviceName, 'Samsung');
    expect(provider.pairedChild?.id, 'c1');
    expect(provider.pairedChild?.deviceUid, 'd1');
    expect(repo.codeOf(code), isNull, reason: 'code is deleted after pairing');
    expect(await repo.isPairedWith(childId: 'c1', deviceUid: 'd1'), isTrue);
  });

  test('expires after 10 minutes and deletes the code', () async {
    await provider.start();
    final code = provider.code!.code;

    // Đồng hồ của provider nhảy qua 10 phút; chờ thật hơn 1 giây để
    // Timer.periodic kiểm tra lại.
    now = now.add(const Duration(minutes: 10));
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    await pumpEventQueue();

    expect(provider.status, ParentPairingStatus.expired);
    expect(repo.codeOf(code), isNull);
  });

  test('start again creates a new code and drops the old one', () async {
    await provider.start();
    final first = provider.code!.code;

    await provider.start();

    expect(provider.code!.code, isNot(first));
    expect(repo.codeOf(first), isNull);
    expect(provider.status, ParentPairingStatus.waiting);
  });

  test('closing the screen before pairing deletes the code', () async {
    final other = ParentPairingProvider(
      repository: repo,
      child: child,
      parentUid: 'p1',
      clock: () => now,
    );
    await other.start();
    final code = other.code!.code;

    other.dispose();
    await pumpEventQueue();

    expect(repo.codeOf(code), isNull);
  });
}
