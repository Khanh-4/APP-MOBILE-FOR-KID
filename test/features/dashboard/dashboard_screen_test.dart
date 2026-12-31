import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/core/routes.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/repositories/fake_child_repository.dart';
import 'package:kidtime/data/repositories/request_repository.dart';
import 'package:kidtime/features/dashboard/child_usage_today.dart';
import 'package:kidtime/features/dashboard/children_provider.dart';
import 'package:kidtime/features/dashboard/dashboard_screen.dart';
import 'package:kidtime/features/reports/firestore_usage_report.dart';
import 'package:kidtime/features/requests/requests_provider.dart';
import 'package:provider/provider.dart';

void main() {
  Future<FakeChildRepository> pumpDashboard(
    WidgetTester tester,
    List<ChildProfile> seed, {
    Stream<Map<String, ChildUsageToday>>? usageUpdates,
  }) async {
    final repo = FakeChildRepository(seed: seed);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ChildrenProvider(
          repository: repo,
          parentUid: 'p1',
          usageUpdates: usageUpdates,
        ),
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('shows each child and lets the parent pause a paired device', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      [
        ChildProfile(
          id: 'a',
          parentUid: 'p1',
          name: 'Bé An',
          birthYear: 2016,
          deviceName: 'Samsung A15',
          batteryLevel: 76,
          lastSeen: DateTime(2026, 12, 17, 9, 30),
        ),
        const ChildProfile(
          id: 'b',
          parentUid: 'p1',
          name: 'Bé Bình',
          birthYear: 2019,
        ),
      ],
      usageUpdates: Stream.value({
        'a': ChildUsageToday(
          totalMinutes: 90,
          allowedMinutes: 120,
          apps: const [
            AppUsage(name: 'YouTube', minutes: 42),
            AppUsage(name: 'Chrome', minutes: 15),
            AppUsage(name: 'Roblox', minutes: 18),
            AppUsage(name: 'Maps', minutes: 8),
            AppUsage(name: 'Camera', minutes: 6),
            AppUsage(name: 'Clock', minutes: 1),
          ],
        ),
      }),
    );

    expect(find.text('Bé An'), findsOneWidget);
    expect(find.text('Samsung A15 · Pin 76%'), findsOneWidget);
    expect(find.text('Chưa liên kết máy'), findsOneWidget);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsOneWidget);

    expect(find.text('Lần online cuối: 09:30 · 17/12/2026'), findsOneWidget);
    expect(find.text('90 phút'), findsOneWidget);
    expect(find.text('30 phút'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Clock'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Roblox')).dy,
      lessThan(tester.getTopLeft(find.text('Chrome')).dy),
    );

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(find.text('90 phút'), findsOneWidget);
  });

  testWidgets('updates daily usage and recovers after the data source fails', (
    tester,
  ) async {
    final usage = StreamController<Map<String, ChildUsageToday>>();
    addTearDown(usage.close);
    await pumpDashboard(tester, const [
      ChildProfile(
        id: 'a',
        parentUid: 'p1',
        name: 'Bé An',
        birthYear: 2016,
        deviceName: 'Android',
      ),
    ], usageUpdates: usage.stream);

    expect(find.text('Đang tải dữ liệu sử dụng…'), findsOneWidget);
    usage.add({
      'a': ChildUsageToday(totalMinutes: 20, allowedMinutes: 10, apps: []),
    });
    await tester.pumpAndSettle();
    expect(find.text('20 phút'), findsOneWidget);
    expect(find.text('0 phút'), findsOneWidget);

    usage.addError(StateError('offline'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Không tải được dữ liệu sử dụng'),
      findsOneWidget,
    );
    expect(find.text('Bé An'), findsOneWidget);
    expect(find.text('20 phút'), findsNothing);

    usage.add({
      'a': ChildUsageToday(
        totalMinutes: 25,
        apps: const [AppUsage(name: 'YouTube', minutes: 25)],
      ),
      'other': ChildUsageToday(totalMinutes: 99, apps: []),
    });
    await tester.pumpAndSettle();
    expect(find.text('Chưa đặt giới hạn'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('99 phút'), findsNothing);
    expect(find.textContaining('Không tải được dữ liệu sử dụng'), findsNothing);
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
    await pumpDashboard(tester, []);

    expect(find.textContaining('Chưa có con nào'), findsOneWidget);
  });

  testWidgets('opens live Firestore usage report without demo label', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    await db
        .collection('children')
        .doc('a')
        .collection('usage')
        .doc('2026-12-24')
        .set({
          'totalMin': 75,
          'apps': {
            'com.clock': {'name': 'Clock', 'min': 12},
          },
        });
    final repo = FakeChildRepository(
      seed: const [
        ChildProfile(
          id: 'a',
          parentUid: 'p1',
          name: 'Bé An',
          birthYear: 2016,
          deviceUid: 'd1',
          deviceName: 'Android',
        ),
      ],
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ChildrenProvider(
          repository: repo,
          parentUid: 'p1',
          firestoreReport: FirestoreUsageReport(firestore: db),
          clock: () => DateTime(2026, 12, 24, 13),
        ),
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Xem thống kê'));
    await tester.pumpAndSettle();

    expect(find.text('Thống kê'), findsOneWidget);
    expect(find.text('Dữ liệu mẫu'), findsNothing);
    expect(find.text('75 phút'), findsOneWidget);
    expect(find.text('Chưa đủ dữ liệu để so sánh'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(6));

    await tester.tap(find.text('Theo ứng dụng'));
    await tester.pumpAndSettle();
    expect(find.text('Clock'), findsOneWidget);
    expect(find.text('12 phút'), findsOneWidget);
  });

  testWidgets('new child request reaches the parent inbox', (tester) async {
    final childRepo = FakeChildRepository(
      seed: const [
        ChildProfile(
          id: 'a',
          parentUid: 'p1',
          name: 'Bé An',
          birthYear: 2016,
          deviceUid: 'device-a',
        ),
      ],
    );
    final requestRepo = FakeRequestRepository();
    addTearDown(childRepo.dispose);
    addTearDown(requestRepo.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                ChildrenProvider(repository: childRepo, parentUid: 'p1'),
          ),
          ChangeNotifierProvider(
            create: (_) => RequestsProvider(
              children: childRepo,
              requests: requestRepo,
              parentUid: 'p1',
            ),
          ),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Thông báo'));
    await tester.pumpAndSettle();
    await requestRepo.sendExtraTime(
      childId: 'a',
      minutes: 15,
      reason: 'Bài tập',
    );
    await tester.pumpAndSettle();

    expect(find.text('Yêu cầu mới'), findsOneWidget);
    expect(find.text('Bé An xin thêm 15 phút.'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('AppBar keeps distinct icons and full title on narrow screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final childRepo = FakeChildRepository(seed: const []);
    final reqRepo = FakeRequestRepository(seed: const []);
    final childrenProvider = ChildrenProvider(
      repository: childRepo,
      parentUid: 'p1',
    );
    final requestsProvider = RequestsProvider(
      children: childRepo,
      requests: reqRepo,
      parentUid: 'p1',
    );
    addTearDown(childrenProvider.dispose);
    addTearDown(requestsProvider.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: childrenProvider),
          ChangeNotifierProvider.value(value: requestsProvider),
        ],
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Các con của bạn'), findsOneWidget);
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.byIcon(Icons.notifications_outlined), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);
    expect(find.byIcon(Icons.logout), findsOneWidget);
    expect(find.byIcon(Icons.notifications_none), findsNothing);
  });
}
