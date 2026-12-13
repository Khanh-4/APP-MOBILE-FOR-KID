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

  test('notifies loading then done', () async {
    final provider = UsageProvider(bridge: FakeNativeBridge());
    final loadingStates = <bool>[];
    provider.addListener(() => loadingStates.add(provider.isLoading));

    await provider.refresh();

    expect(loadingStates, [true, false]);
  });
}
