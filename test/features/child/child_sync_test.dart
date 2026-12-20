import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/repositories/child_device_repository.dart';
import 'package:kidtime/features/child/child_sync.dart';
import 'package:kidtime/native/fake_native_bridge.dart';
import 'package:kidtime/native/native_bridge.dart';

void main() {
  late FakeChildDeviceRepository repo;
  late FakeNativeBridge bridge;
  late ChildSync sync;

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  setUp(() {
    repo = FakeChildDeviceRepository();
    bridge = FakeNativeBridge();
    sync = ChildSync(childId: 'c1', repository: repo, bridge: bridge);
  });

  tearDown(() => repo.dispose());

  test('start runs the service with the real childId', () async {
    await sync.start();
    expect(bridge.monitoring.running, isTrue);
    expect(bridge.monitoring.childId, 'c1');
    expect(repo.watchedChildId, 'c1');
  });

  test('every rules change from Firestore reaches the service', () async {
    await sync.start();

    repo.emit({'paused': false});
    await settle();
    expect(bridge.rules, {'paused': false});

    repo.emit({
      'dailyLimitMin': {'mon': 60},
      'paused': true,
    });
    await settle();
    expect(bridge.rules?['paused'], isTrue);
    expect(sync.rulesSyncedAt, isNotNull);
    expect(sync.errorMessage, isNull);
  });

  test('start twice listens once', () async {
    await sync.start();
    await sync.start();
    expect(repo.listenerCount, 1);
  });

  test('missing Usage Access is reported but rules still arrive', () async {
    bridge.permissions = const PermissionStatus(
      usage: false,
      overlay: true,
      notifications: true,
      batteryIgnored: true,
      location: LocationPermission.always,
    );
    await sync.start();
    expect(sync.errorMessage, contains(NativeBridgeException.permissionDenied));

    repo.emit({'paused': true});
    await settle();
    expect(bridge.rules, {'paused': true});
  });

  test('a Firestore error keeps the last rules on the device', () async {
    await sync.start();
    repo.emit({'paused': true});
    await settle();

    repo.emitError(Exception('permission-denied'));
    await settle();
    expect(sync.errorMessage, isNotNull);
    expect(bridge.rules, {'paused': true});
  });

  test('dispose stops listening but leaves the service running', () async {
    await sync.start();
    sync.dispose();
    await settle();
    expect(repo.listenerCount, 0);
    expect(bridge.monitoring.running, isTrue);
  });
}
