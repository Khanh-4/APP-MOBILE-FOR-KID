import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/core/routes.dart';
import 'package:kidtime/data/local/device_store.dart';
import 'package:kidtime/data/models/app_user.dart';
import 'package:kidtime/data/repositories/auth_repository.dart';
import 'package:kidtime/data/repositories/child_repository.dart';
import 'package:kidtime/data/repositories/fake_auth_repository.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/data/repositories/pairing_repository.dart';
import 'package:kidtime/features/auth/auth_state_provider.dart';
import 'package:kidtime/features/pairing/add_child_screen.dart';
import 'package:kidtime/features/pairing/child_pairing_gate.dart';
import 'package:kidtime/features/pairing/pairing_qr_screen.dart';
import 'package:kidtime/features/pairing/pairing_scan_screen.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  const parent = AppUser(uid: 'p1', email: 'me@kid.vn');

  late FakeChildRepository children;
  late FakePairingRepository pairing;
  late FakeAuthRepository auth;

  // Tạo repository NGAY TRONG thân testWidgets (không trong setUp): stream của
  // chúng phải thuộc vùng thời gian giả thì tester.pump() mới chạy tới.
  void createRepos({bool signedIn = true}) {
    children = FakeChildRepository(seed: const []);
    pairing = FakePairingRepository(
      onComplete: (code) => children.markPaired(
        code.childId,
        deviceUid: code.deviceUid!,
        name: code.deviceName,
      ),
    );
    auth = FakeAuthRepository(signedIn: signedIn ? parent : null);
  }

  Widget app({required Widget home, DeviceStore? store}) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: auth),
        Provider<ChildRepository>.value(value: children),
        Provider<PairingRepository>.value(value: pairing),
        Provider<DeviceStore>.value(value: store ?? MemoryDeviceStore()),
        // Tạo ngay để phiên đăng nhập sẵn sàng như khi đi qua ParentGate.
        ChangeNotifierProvider(
          lazy: false,
          create: (_) => AuthStateProvider(repository: auth),
        ),
      ],
      child: MaterialApp(
        home: home,
        routes: {
          AppRoutes.addChild: AddChildScreen.route,
          AppRoutes.pairChild: PairingQrScreen.route,
          AppRoutes.childRules: (context) =>
              const Scaffold(body: Text('rules screen')),
        },
      ),
    );
  }

  testWidgets('parent adds a child, sees a QR code, and pairing completes', (
    tester,
  ) async {
    createRepos();
    await tester.pumpWidget(
      app(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.addChild),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), 'Bé An');
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('${DateTime.now().year - 8}').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('🐰'));
    await tester.tap(find.text('🐰'));
    await tester.pump();
    await tester.ensureVisible(find.text('Tiếp tục'));
    await tester.tap(find.text('Tiếp tục'));
    await pumpUntil(tester, find.byType(QrImageView));

    expect(find.text('Liên kết máy của Bé An'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    final added = await children.watchChildren('p1').first;
    expect(added.single.name, 'Bé An');
    expect(added.single.avatar, 'rabbit');

    // Máy con quét mã.
    final code = pairing.codeOf('AAAAA2')!;
    await pairing.claimCode(
      code: code.code,
      deviceUid: 'device-1',
      deviceName: 'Samsung A15',
    );
    await pumpUntil(tester, find.text('Đã liên kết máy của Bé An'));

    expect(find.text('Đã liên kết máy của Bé An'), findsOneWidget);
    expect(find.text('Samsung A15'), findsOneWidget);
    final paired = await children.watchChildren('p1').first;
    expect(paired.single.deviceUid, 'device-1');

    await tester.tap(find.text('Đặt luật cho con'));
    await tester.pumpAndSettle();
    expect(find.text('rules screen'), findsOneWidget);
  });

  testWidgets('add child form requires a name and a birth year', (
    tester,
  ) async {
    createRepos();
    await tester.pumpWidget(app(home: const SizedBox()));
    await tester.pump();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed(AppRoutes.addChild);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Tiếp tục'));
    await tester.tap(find.text('Tiếp tục'));
    await tester.pump();

    expect(find.text('Nhập tên của con'), findsOneWidget);
    expect(find.text('Chọn năm sinh'), findsOneWidget);
  });

  testWidgets('unpaired child device shows the scan screen and pairs', (
    tester,
  ) async {
    createRepos(signedIn: false);
    final store = MemoryDeviceStore();
    final code = await pairing.createCode(parentUid: 'p1', childId: 'c1');

    await tester.pumpWidget(
      app(
        store: store,
        home: ChildPairingGate(
          deviceName: () async => 'Samsung A15',
          scanner: const ColoredBox(color: Colors.black),
          builder: (context) =>
              Text('home of ${context.read<PairedChild>().childId}'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PairingScanScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), code.code.toLowerCase());
    await tester.tap(find.text('Liên kết'));
    await pumpUntil(tester, find.textContaining('Đang chờ bố mẹ xác nhận'));

    await pairing.completePairing(pairing.codeOf(code.code)!);
    await pumpUntil(tester, find.text('home of c1'));

    expect(find.text('home of c1'), findsOneWidget);
    expect(await store.pairedChildId(), 'c1');
  });

  testWidgets('already paired device goes straight to the child home', (
    tester,
  ) async {
    createRepos();
    await tester.pumpWidget(
      app(
        store: MemoryDeviceStore(pairedChildId: 'c9'),
        home: ChildPairingGate(
          deviceName: () async => 'Samsung A15',
          scanner: const SizedBox(),
          builder: (context) =>
              Text('home of ${context.read<PairedChild>().childId}'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('home of c9'), findsOneWidget);
    expect(find.byType(PairingScanScreen), findsNothing);
  });

  testWidgets('child sees an error for an unknown code', (tester) async {
    createRepos(signedIn: false);
    await tester.pumpWidget(
      app(
        home: ChildPairingGate(
          deviceName: () async => 'Samsung A15',
          scanner: const SizedBox(),
          builder: (_) => const Text('home'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'ZZZ999');
    await tester.tap(find.text('Liên kết'));
    await pumpUntil(tester, find.textContaining('Không tìm thấy mã'));

    expect(find.text('Thử lại'), findsOneWidget);
  });
}

/// Pump từng nhịp ngắn cho tới khi thấy [finder]. Khác pumpAndSettle: không
/// bị kẹt bởi vòng xoay hay con trỏ nhấp nháy.
Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 50 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(finder, findsWidgets);
}
