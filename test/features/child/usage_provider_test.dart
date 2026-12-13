import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/child/usage_provider.dart';
import 'package:kidtime/native/fake_native_bridge.dart';
import 'package:kidtime/native/native_bridge.dart';

const _noUsagePermission = PermissionStatus(
  usage: false,
  overlay: false,
  notifications: true,
  batteryIgnored: false,
  location: LocationPermission.none,
);

void main() {
  test('keeps the latest native events, newest first', () async {
    final bridge = FakeNativeBridge();
    final provider = UsageProvider(bridge: bridge);
    var notified = 0;
    provider.addListener(() => notified++);

    for (var i = 1; i <= UsageProvider.maxRecentEvents + 1; i++) {
      bridge.emit(WarningEvent(minutesLeft: i));
    }
    bridge.emit(const LockShownEvent(reason: 'paused'));
    await Future<void>.delayed(Duration.zero);

    expect(provider.recentEvents, hasLength(UsageProvider.maxRecentEvents));
    expect(provider.recentEvents.first, const LockShownEvent(reason: 'paused'));
    expect(notified, UsageProvider.maxRecentEvents + 2);
    provider.dispose();
  });

  test('stops listening to native events after dispose', () async {
    final bridge = FakeNativeBridge();
    UsageProvider(bridge: bridge).dispose();

    // Không còn ai nghe: emit sau dispose không được gọi notifyListeners.
    bridge.emit(const WarningEvent(minutesLeft: 1));
    await Future<void>.delayed(Duration.zero);
  });

  test('refresh loads usage when permission is granted', () async {
    final provider = UsageProvider(bridge: FakeNativeBridge());

    await provider.refresh();

    expect(provider.hasUsagePermission, isTrue);
    expect(provider.usage, FakeNativeBridge.demoUsage);
    expect(provider.errorMessage, isNull);
    expect(provider.isLoading, isFalse);
  });

  test('refresh without permission skips reading usage', () async {
    final provider = UsageProvider(
      bridge: FakeNativeBridge(permissions: _noUsagePermission),
    );

    await provider.refresh();

    expect(provider.hasUsagePermission, isFalse);
    expect(provider.usage, isNull);
  });

  test('picks up the new permission on the next refresh', () async {
    final bridge = FakeNativeBridge(permissions: _noUsagePermission);
    final provider = UsageProvider(bridge: bridge);
    await provider.refresh();

    bridge.permissions = FakeNativeBridge.grantedAll;
    await provider.refresh();

    expect(provider.usage, isNotNull);
  });

  test('openUsageSettings opens the usage access page', () async {
    final bridge = FakeNativeBridge();

    await UsageProvider(bridge: bridge).openUsageSettings();

    expect(bridge.openedSettings, [PermissionType.usage]);
  });

  test('applyRules forwards the rules to the native service', () async {
    final bridge = FakeNativeBridge();
    final provider = UsageProvider(bridge: bridge);

    final ok = await provider.applyRules({'paused': true});

    expect(ok, isTrue);
    expect(bridge.rules, {'paused': true});
  });

  test('startMonitoring turns the service on for the child', () async {
    final provider = UsageProvider(bridge: FakeNativeBridge());

    final started = await provider.startMonitoring('child-an');

    expect(started, isTrue);
    expect(provider.monitoring.running, isTrue);
    expect(provider.monitoring.childId, 'child-an');
  });

  test('startMonitoring without usage access reports an error', () async {
    final provider = UsageProvider(
      bridge: FakeNativeBridge(permissions: _noUsagePermission),
    );

    final started = await provider.startMonitoring('child-an');

    expect(started, isFalse);
    expect(provider.monitoring.enabled, isFalse);
    expect(provider.errorMessage, contains('PERMISSION_DENIED'));
  });

  test('stopMonitoring keeps running when the PIN is refused', () async {
    final bridge = FakeNativeBridge();
    final provider = UsageProvider(bridge: bridge);
    await provider.startMonitoring('child-an');
    bridge.allowStop = false;

    final stopped = await provider.stopMonitoring(pin: '0000');

    expect(stopped, isFalse);
    expect(provider.monitoring.running, isTrue);
    expect(bridge.stopPins, ['0000']);
  });

  test('stopMonitoring turns the service off', () async {
    final provider = UsageProvider(bridge: FakeNativeBridge());
    await provider.startMonitoring('child-an');

    expect(await provider.stopMonitoring(), isTrue);
    expect(provider.monitoring, MonitoringStatus.off);
  });

  test('notifies loading then done', () async {
    final provider = UsageProvider(bridge: FakeNativeBridge());
    final loadingStates = <bool>[];
    provider.addListener(() => loadingStates.add(provider.isLoading));

    await provider.refresh();

    expect(loadingStates, [true, false]);
  });
}
