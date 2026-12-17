import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/core/routes.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/features/dashboard/children_provider.dart';
import 'package:kidtime/features/dashboard/dashboard_screen.dart';
import 'package:provider/provider.dart';

void main() {
  Future<FakeChildRepository> pumpDashboard(
    WidgetTester tester,
    List<ChildProfile> seed,
  ) async {
    final repo = FakeChildRepository(seed: seed);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ChildrenProvider(repository: repo, parentUid: 'p1'),
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pump();
    return repo;
  }

  testWidgets('shows each child and lets the parent pause a paired device', (
    tester,
  ) async {
    await pumpDashboard(tester, const [
      ChildProfile(
        id: 'a',
        parentUid: 'p1',
        name: 'Bé An',
        birthYear: 2016,
        deviceName: 'Samsung A15',
        batteryLevel: 76,
      ),
      ChildProfile(id: 'b', parentUid: 'p1', name: 'Bé Bình', birthYear: 2019),
    ]);

    expect(find.text('Bé An'), findsOneWidget);
    expect(find.text('Samsung A15 · Pin 76%'), findsOneWidget);
    expect(find.text('Chưa liên kết máy'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('tapping a child opens pairing or rules, FAB adds a child', (
    tester,
  ) async {
    final repo = FakeChildRepository(
      seed: const [
        ChildProfile(
          id: 'a',
          parentUid: 'p1',
          name: 'Bé An',
          birthYear: 2016,
          deviceUid: 'd1',
          deviceName: 'Samsung A15',
        ),
        ChildProfile(
          id: 'b',
          parentUid: 'p1',
          name: 'Bé Bình',
          birthYear: 2019,
        ),
      ],
    );
    Widget page(String name) => Builder(
      builder: (context) => Scaffold(
        body: Text(
          '$name ${(ModalRoute.of(context)!.settings.arguments as ChildProfile?)?.name}',
        ),
      ),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ChildrenProvider(repository: repo, parentUid: 'p1'),
        child: MaterialApp(
          home: const DashboardScreen(),
          routes: {
            AppRoutes.pairChild: (_) => page('pair'),
            AppRoutes.childRules: (_) => page('rules'),
            AppRoutes.addChild: (_) => page('add'),
          },
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Bé Bình'));
    await tester.pumpAndSettle();
    expect(find.text('pair Bé Bình'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bé An'));
    await tester.pumpAndSettle();
    expect(find.text('rules Bé An'), findsOneWidget);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Thêm con'));
    await tester.pumpAndSettle();
    expect(find.text('add null'), findsOneWidget);
  });

  testWidgets('shows an empty state when there are no children', (
    tester,
  ) async {
    await pumpDashboard(tester, const []);

    expect(find.textContaining('Chưa có con nào'), findsOneWidget);
  });
}
