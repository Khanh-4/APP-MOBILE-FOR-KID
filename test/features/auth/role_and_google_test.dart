import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:kidtime/app.dart';
import 'package:kidtime/data/local/device_store.dart';
import 'package:kidtime/data/repositories/auth_repository.dart';
import 'package:kidtime/data/repositories/child_device_repository.dart';
import 'package:kidtime/data/repositories/fake_auth_repository.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/data/repositories/firebase_auth_repository.dart';
import 'package:kidtime/data/repositories/pairing_repository.dart';
import 'package:kidtime/data/repositories/request_repository.dart';
import 'package:kidtime/data/repositories/rules_repository.dart';
import 'package:kidtime/features/auth/auth_state_provider.dart';
import 'package:kidtime/features/auth/login_screen.dart';
import 'package:kidtime/features/auth/role_selection_screen.dart';
import 'package:kidtime/features/dashboard/dashboard_screen.dart';
import 'package:kidtime/native/fake_native_bridge.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    required MemoryDeviceStore store,
    FakeAuthRepository? auth,
    DeviceRole? initialRole,
  }) async {
    await tester.pumpWidget(
      KidTimeApp(
        authRepository: auth ?? FakeAuthRepository(),
        childRepository: FakeChildRepository(seed: const []),
        pairingRepository: FakePairingRepository(),
        rulesRepository: FakeRulesRepository(),
        requestRepository: FakeRequestRepository(),
        childDeviceRepository: FakeChildDeviceRepository(),
        deviceStore: store,
        nativeBridge: FakeNativeBridge(),
        initialRole: initialRole,
      ),
    );
    await tester.pumpAndSettle();
  }

  group('FR-02: the device remembers its role', () {
    testWidgets('choosing parent saves the role and replaces the screen', (
      tester,
    ) async {
      final store = MemoryDeviceStore();
      await pumpApp(tester, store: store);
      expect(find.byType(RoleSelectionScreen), findsOneWidget);

      await tester.tap(find.text('Tôi là phụ huynh'));
      await tester.pumpAndSettle();

      expect(await store.role(), DeviceRole.parent);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
    });

    testWidgets('a saved role opens its screen; "Đổi vai trò" goes back', (
      tester,
    ) async {
      final store = MemoryDeviceStore(role: DeviceRole.parent);
      await pumpApp(tester, store: store, initialRole: DeviceRole.parent);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);

      await tester.tap(find.text('Đổi vai trò'));
      await tester.pumpAndSettle();

      expect(find.byType(RoleSelectionScreen), findsOneWidget);
      expect(await store.role(), isNull);
    });

    test('a device paired by an older version starts as a child', () async {
      expect(await startupRole(MemoryDeviceStore()), isNull);
      expect(
        await startupRole(MemoryDeviceStore(pairedChildId: 'c1')),
        DeviceRole.child,
      );
      expect(
        await startupRole(
          MemoryDeviceStore(pairedChildId: 'c1', role: DeviceRole.parent),
        ),
        DeviceRole.parent,
      );
    });
  });

  group('FR-01: Google sign-in', () {
    testWidgets('"Tiếp tục với Google" signs in and opens the dashboard', (
      tester,
    ) async {
      final auth = FakeAuthRepository();
      await pumpApp(
        tester,
        store: MemoryDeviceStore(role: DeviceRole.parent),
        auth: auth,
        initialRole: DeviceRole.parent,
      );

      await tester.tap(find.text('Tiếp tục với Google'));
      await tester.pumpAndSettle();

      expect(auth.currentUser?.email, 'me@gmail.com');
      expect(find.byType(DashboardScreen), findsOneWidget);
    });

    test('closing the Google account picker is not an error', () async {
      final auth = FakeAuthRepository()..nextError = AuthErrorCode.cancelled;
      final provider = AuthStateProvider(repository: auth);

      final ok = await provider.signInWithGoogle();

      expect(ok, isFalse);
      expect(provider.errorMessage, isNull);
      provider.dispose();
    });

    test('a missing Google setup gets a helpful message', () async {
      final auth = FakeAuthRepository()
        ..nextError = AuthErrorCode.googleNotConfigured;
      final provider = AuthStateProvider(repository: auth);

      await provider.signInWithGoogle();

      expect(provider.errorMessage, contains('README'));
      provider.dispose();
    });

    test('Google and Firebase error codes are mapped', () {
      expect(
        googleErrorCode(GoogleSignInExceptionCode.canceled),
        AuthErrorCode.cancelled,
      );
      expect(
        googleErrorCode(GoogleSignInExceptionCode.clientConfigurationError),
        AuthErrorCode.googleNotConfigured,
      );
      expect(
        googleErrorCode(GoogleSignInExceptionCode.unknownError),
        AuthErrorCode.unknown,
      );
      expect(
        authErrorFromFirebase('account-exists-with-different-credential'),
        AuthErrorCode.accountExistsWithOtherMethod,
      );
    });
  });
}
