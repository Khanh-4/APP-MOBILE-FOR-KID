import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/child/permission_setup_provider.dart';
import 'package:kidtime/native/fake_native_bridge.dart';
import 'package:kidtime/native/native_bridge.dart';

PermissionStatus _status({
  bool usage = false,
  bool overlay = false,
  bool notifications = false,
  bool battery = false,
  bool? autostart,
}) => PermissionStatus(
  usage: usage,
  overlay: overlay,
  notifications: notifications,
  batteryIgnored: battery,
  location: LocationPermission.none,
  autostart: autostart,
);

void main() {
  test('shows setup until the required permissions are granted', () async {
    final bridge = FakeNativeBridge(permissions: _status(usage: true));
    final provider = PermissionSetupProvider(bridge: bridge);

    await provider.refresh();

    expect(provider.requiredGranted, isFalse);
    expect(provider.grantedCount, 1);
    expect(provider.showSetup, isTrue);

    // continueToHome không có tác dụng khi còn thiếu quyền bắt buộc.
    provider.continueToHome();
    expect(provider.showSetup, isTrue);
  });

  test('skips setup when everything is already granted', () async {
    final provider = PermissionSetupProvider(bridge: FakeNativeBridge());

    await provider.refresh();

    expect(provider.allGranted, isTrue);
    expect(provider.showSetup, isFalse);
  });

  test('optional permissions can be skipped with continueToHome', () async {
    final provider = PermissionSetupProvider(
      bridge: FakeNativeBridge(
        permissions: _status(usage: true, overlay: true),
      ),
    );
    await provider.refresh();
    expect(provider.showSetup, isTrue);

    provider.continueToHome();

    expect(provider.showSetup, isFalse);
  });

  test('autostart is a step only on devices that have it', () async {
    final bridge = FakeNativeBridge(
      permissions: _status(
        usage: true,
        overlay: true,
        notifications: true,
        battery: true,
        autostart: false,
      ),
    );
    final provider = PermissionSetupProvider(bridge: bridge);

    await provider.refresh();
    expect(provider.steps, contains(PermissionStep.autostart));
    expect(provider.showSetup, isTrue);

    await provider.grant(PermissionStep.autostart);
    expect(bridge.openedSettings, [PermissionType.autostart]);

    bridge.permissions = FakeNativeBridge.grantedAll;
    await provider.refresh();
    expect(provider.steps, isNot(contains(PermissionStep.autostart)));
    expect(provider.showSetup, isFalse);
  });

  test('losing a required permission brings the setup back', () async {
    final bridge = FakeNativeBridge(
      permissions: _status(usage: true, overlay: true),
    );
    final provider = PermissionSetupProvider(bridge: bridge);
    await provider.refresh();
    provider.continueToHome();

    bridge.permissions = _status(usage: true);
    await provider.refresh();

    expect(provider.showSetup, isTrue);
  });

  test('settings-only permissions open their settings page', () async {
    final bridge = FakeNativeBridge(permissions: _status());
    final provider = PermissionSetupProvider(bridge: bridge);

    await provider.grant(PermissionStep.overlay);
    await provider.grant(PermissionStep.battery);

    expect(bridge.openedSettings, [
      PermissionType.overlay,
      PermissionType.battery,
    ]);
  });

  test('notifications use the dialog without opening settings', () async {
    final bridge = FakeNativeBridge(permissions: _status());
    final provider = PermissionSetupProvider(bridge: bridge);

    await provider.grant(PermissionStep.notifications);

    expect(provider.isGranted(PermissionStep.notifications), isTrue);
    expect(bridge.openedSettings, isEmpty);
  });

  test('a refused notification dialog falls back to settings', () async {
    final bridge = FakeNativeBridge(permissions: _status())
      ..denyNotificationDialog = true;
    final provider = PermissionSetupProvider(bridge: bridge);

    await provider.grant(PermissionStep.notifications);

    expect(provider.isGranted(PermissionStep.notifications), isFalse);
    expect(bridge.openedSettings, [PermissionType.notifications]);
  });
}
