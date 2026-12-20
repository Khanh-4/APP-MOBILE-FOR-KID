import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/repositories/child_device_repository.dart';
import 'package:kidtime/features/child/child_sync.dart';
import 'package:kidtime/features/child/child_today_provider.dart';
import 'package:kidtime/native/fake_native_bridge.dart';
import 'package:kidtime/native/native_bridge.dart';

void main() {
  late FakeChildDeviceRepository repo;
  late FakeNativeBridge bridge;
  late ChildSync sync;
  late ChildTodayProvider provider;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    repo = FakeChildDeviceRepository();
    bridge = FakeNativeBridge(
      usage: const UsageToday(totalMinutes: 30, appMinutes: {}),
    );
    sync = ChildSync(childId: 'c1', repository: repo, bridge: bridge);
    provider = ChildTodayProvider(
      childId: 'c1',
      repository: repo,
      sync: sync,
      bridge: bridge,
      clock: () => DateTime(2026, 12, 19, 15), // thứ Bảy
    );
  });

  tearDown(() async {
    provider.dispose();
    sync.dispose();
    await repo.dispose();
  });

  test('waits until profile, rules and usage have all arrived', () async {
    await settle();
    expect(provider.today, isNull);

    repo.emitProfile(const ChildProfile(name: 'Bin'));
    await settle();
    expect(provider.today, isNull, reason: 'chưa có luật');

    await sync.start();
    repo.emit({
      'dailyLimitMin': {'sat': 60},
      'paused': false,
    });
    await settle();
    expect(provider.today?.childName, 'Bin');
    expect(provider.today?.allowance.remainingMinutes, 30);
  });

  test('a rules change from the parent updates the screen at once', () async {
    repo.emitProfile(const ChildProfile(name: 'Bin'));
    await sync.start();
    repo.emit({
      'dailyLimitMin': {'sat': 60},
      'paused': false,
    });
    await settle();

    repo.emit({
      'dailyLimitMin': {'sat': 60},
      'bonus': {'date': '2026-12-19', 'minutes': 15},
      'paused': true,
    });
    await settle();
    expect(provider.today?.allowance.remainingMinutes, 45);
    expect(provider.today?.paused, isTrue);
  });

  test('refresh reads new minutes from the service', () async {
    repo.emitProfile(const ChildProfile(name: 'Bin'));
    await sync.start();
    repo.emit({
      'dailyLimitMin': {'sat': 60},
      'paused': false,
    });
    await settle();

    bridge.usage = const UsageToday(totalMinutes: 50, appMinutes: {});
    await provider.refresh();
    expect(provider.today?.allowance.remainingMinutes, 10);
  });
}
