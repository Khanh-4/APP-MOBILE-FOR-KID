import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/child/usage_provider.dart';
import 'package:kidtime/features/child/usage_spike_screen.dart';
import 'package:kidtime/native/fake_native_bridge.dart';
import 'package:kidtime/native/native_bridge.dart';
import 'package:provider/provider.dart';

Widget _wrap(FakeNativeBridge bridge) => MaterialApp(
  home: ChangeNotifierProvider(
    create: (_) => UsageProvider(bridge: bridge),
    child: const UsageSpikeScreen(),
  ),
);

void main() {
  testWidgets('shows total minutes and apps sorted by usage', (tester) async {
    await tester.pumpWidget(_wrap(FakeNativeBridge()));
    await tester.pumpAndSettle();

    expect(find.text('87'), findsOneWidget);
    final youtube = tester.getTopLeft(find.text('com.google.android.youtube'));
    final chrome = tester.getTopLeft(find.text('com.android.chrome'));
    expect(youtube.dy, lessThan(chrome.dy));
  });

  testWidgets('asks to open settings when usage access is off', (tester) async {
    final bridge = FakeNativeBridge(
      permissions: const PermissionStatus(
        usage: false,
        overlay: false,
        notifications: false,
        batteryIgnored: false,
        location: LocationPermission.none,
      ),
    );
    await tester.pumpWidget(_wrap(bridge));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mở Cài đặt'));

    expect(bridge.openedSettings, [PermissionType.usage]);
  });
}
