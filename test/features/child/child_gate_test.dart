import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/child/child_gate.dart';
import 'package:kidtime/features/child/child_home_screen.dart';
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
}
