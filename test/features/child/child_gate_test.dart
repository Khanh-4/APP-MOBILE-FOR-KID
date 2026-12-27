import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/repositories/child_device_repository.dart';
import 'package:kidtime/features/child/child_gate.dart';
import 'package:kidtime/features/child/child_home_screen.dart';
import 'package:kidtime/features/child/child_sync.dart';
import 'package:kidtime/features/child/permission_setup_provider.dart';
import 'package:kidtime/features/child/permission_setup_screen.dart';
import 'package:kidtime/native/fake_native_bridge.dart';
import 'package:kidtime/native/native_bridge.dart';
import 'package:provider/provider.dart';

const _onlyUsage = PermissionStatus(
  usage: true,
  overlay: false,
  notifications: false,
  batteryIgnored: false,
  location: LocationPermission.none,
);

/// Đủ quyền bắt buộc, còn thiếu các quyền "Nên bật".
const _onlyRequired = PermissionStatus(
  usage: true,
  overlay: true,
  notifications: false,
  batteryIgnored: false,
  location: LocationPermission.none,
);

Future<FakeNativeBridge> _pumpGateWithSync(
  WidgetTester tester,
  PermissionStatus permissions,
) async {
  final bridge = FakeNativeBridge(permissions: permissions);
  final repo = FakeChildDeviceRepository();
  addTearDown(repo.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => PermissionSetupProvider(bridge: bridge),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                ChildSync(childId: 'c1', repository: repo, bridge: bridge),
          ),
        ],
        child: const ChildGate(),
      ),
    ),
  );
  await _settle(tester);
  return bridge;
}

Future<void> _pumpGate(WidgetTester tester, FakeNativeBridge bridge) async {
  await tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider(
        create: (_) => PermissionSetupProvider(bridge: bridge),
        child: const ChildGate(),
      ),
    ),
  );
  await _settle(tester);
}

/// Không dùng pumpAndSettle: trang chính hiện vòng quay chờ dữ liệu (không có
/// ChildTodayProvider trong test này) nên animation không bao giờ dừng.
/// Bridge giả trả kết quả bằng microtask, vài frame là đủ.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump();
  }
}

void main() {
  testWidgets('goes straight home when all permissions are granted', (
    tester,
  ) async {
    await _pumpGate(tester, FakeNativeBridge());

    expect(find.byType(ChildHomeScreen), findsOneWidget);
    expect(find.byType(PermissionSetupScreen), findsNothing);
  });

  testWidgets('shows the setup and blocks continue while overlay is missing', (
    tester,
  ) async {
    final bridge = FakeNativeBridge(permissions: _onlyUsage);
    await _pumpGate(tester, bridge);

    expect(find.byType(PermissionSetupScreen), findsOneWidget);
    expect(find.textContaining('Đã xong 1/4 bước'), findsOneWidget);
    // ListView chỉ dựng phần đang hiện: cuộn tới nút ở cuối danh sách.
    final continueText = find.text('Tiếp tục');
    await tester.scrollUntilVisible(continueText, 200);
    final continueButton = tester.widget<FilledButton>(
      find.ancestor(of: continueText, matching: find.byType(FilledButton)),
    );
    expect(continueButton.onPressed, isNull);
  });

  testWidgets('returning from settings with permissions opens home', (
    tester,
  ) async {
    final bridge = FakeNativeBridge(permissions: _onlyUsage);
    await _pumpGate(tester, bridge);

    bridge.permissions = FakeNativeBridge.grantedAll;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester);

    expect(find.byType(ChildHomeScreen), findsOneWidget);
  });

  testWidgets('monitoring starts without waiting for the continue button', (
    tester,
  ) async {
    final bridge = await _pumpGateWithSync(tester, _onlyRequired);

    expect(find.byType(PermissionSetupScreen), findsOneWidget);
    expect(bridge.monitoring.running, isTrue);
    expect(bridge.monitoring.childId, 'c1');
  });

  testWidgets('monitoring waits for the required permissions', (tester) async {
    final bridge = await _pumpGateWithSync(tester, _onlyUsage);

    expect(find.byType(PermissionSetupScreen), findsOneWidget);
    expect(bridge.monitoring.running, isFalse);
  });
}
