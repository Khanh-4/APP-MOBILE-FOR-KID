import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/app_user.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/child_repository.dart';
import 'package:kidtime/data/repositories/fake_auth_repository.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/data/repositories/request_repository.dart';
import 'package:kidtime/features/auth/auth_state_provider.dart';
import 'package:kidtime/features/auth/login_screen.dart';
import 'package:kidtime/features/auth/parent_gate.dart';
import 'package:kidtime/features/dashboard/dashboard_screen.dart';
import 'package:provider/provider.dart';

void main() {
  const parent = AppUser(uid: 'p1', email: 'me@kid.vn', displayName: 'Mẹ');

  Future<void> pumpGate(WidgetTester tester, FakeAuthRepository auth) async {
    final children = FakeChildRepository(
      seed: const [
        ChildProfile(id: 'a', parentUid: 'p1', name: 'Bé An', birthYear: 2016),
        ChildProfile(
          id: 'b',
          parentUid: 'p2',
          name: 'Bé Khác',
          birthYear: 2017,
        ),
      ],
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ChildRepository>.value(value: children),
          Provider<RequestRepository>.value(value: FakeRequestRepository()),
          ChangeNotifierProvider(
            create: (_) => AuthStateProvider(repository: auth),
          ),
        ],
        child: const MaterialApp(home: ParentGate()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the login screen when nobody is signed in', (
    tester,
  ) async {
    await pumpGate(tester, FakeAuthRepository());

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
  });

  testWidgets('shows only the signed-in parent\'s children', (tester) async {
    await pumpGate(tester, FakeAuthRepository(signedIn: parent));

    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Bé An'), findsOneWidget);
    expect(find.text('Bé Khác'), findsNothing);
  });

  testWidgets('signing out from the dashboard returns to login', (
    tester,
  ) async {
    await pumpGate(tester, FakeAuthRepository(signedIn: parent));

    await tester.tap(find.byTooltip('Đăng xuất'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
