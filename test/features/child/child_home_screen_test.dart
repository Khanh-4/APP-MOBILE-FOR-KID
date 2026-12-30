import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/domain/daily_allowance.dart';
import 'package:kidtime/features/child/child_home_screen.dart';
import 'package:kidtime/features/child/child_today.dart';
import 'package:kidtime/features/child/lock_screen.dart';
import 'package:kidtime/features/location/child_location_sharing.dart';
import 'package:kidtime/features/location/child_sos_button.dart';

void main() {
  const today = ChildToday(
    childName: 'An',
    allowance: DailyAllowance(
      limitMinutes: 120,
      usedMinutes: 85,
      apps: [
        AppAllowance(appName: 'YouTube', usedMinutes: 45, limitMinutes: 45),
        AppAllowance(appName: 'Minecraft', usedMinutes: 18, limitMinutes: 30),
        AppAllowance(appName: 'Zalo', usedMinutes: 5),
      ],
    ),
  );

  Future<void> pumpHome(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: ChildHomeScreen(today: today)),
    );
  }

  testWidgets('shows greeting, remaining minutes and limited apps only', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(find.text('Chào An!'), findsOneWidget);
    expect(find.text('35'), findsOneWidget);
    expect(find.text('Hôm nay con được dùng 2 giờ'), findsOneWidget);
    expect(find.text('hết giờ'), findsOneWidget);
    expect(find.text("còn 12'"), findsOneWidget);
    expect(find.text('Zalo'), findsNothing);
  });

  testWidgets('SOS shows delivery failure when there is no paired session', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(find.text('SOS · Báo bố mẹ ngay'));
    await tester.pump();

    expect(find.textContaining('Chưa gửi được SOS'), findsOneWidget);
  });

  testWidgets('asking for more time opens the request form', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.text('Xin bố mẹ thêm giờ'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 phút'));
    await tester.tap(find.text('Gửi cho bố mẹ'));
    await tester.pump();

    expect(find.text('Đã gửi! Đang chờ bố mẹ…'), findsOneWidget);
    expect(find.textContaining('Thêm 30 phút'), findsOneWidget);
  });

  testWidgets('the request sheet is full width and only as tall as needed', (
    tester,
  ) async {
    await pumpHome(tester);
    final screen = tester.getSize(find.byType(ChildHomeScreen));

    await tester.tap(find.text('Xin bố mẹ thêm giờ'));
    await tester.pumpAndSettle();
    final compose = tester.getSize(find.byType(BottomSheet));
    expect(compose.width, screen.width);
    expect(compose.height, lessThan(screen.height * 0.6));

    await tester.tap(find.text('Gửi cho bố mẹ'));
    await tester.pumpAndSettle();
    final waiting = tester.getSize(find.byType(BottomSheet));
    expect(waiting.width, screen.width);
    expect(waiting.height, lessThan(compose.height));
  });

  testWidgets(
    'shows the pause banner and minutes used when there is no limit',
    (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const MaterialApp(
          home: ChildHomeScreen(
            today: ChildToday(
              childName: 'Bin',
              allowance: DailyAllowance(limitMinutes: 0, usedMinutes: 75),
              hasDailyLimit: false,
              paused: true,
            ),
          ),
        ),
      );

      expect(find.text('Bố mẹ đang tạm dừng máy'), findsOneWidget);
      expect(find.text('1 giờ 15 phút'), findsOneWidget);
      expect(find.textContaining('chưa đặt giới hạn'), findsOneWidget);
    },
  );

  // Chia sẻ vị trí (FR-13) và SOS (FR-14) giữ trạng thái trong widget: bị dựng
  // lại là việc theo dõi GPS dừng mà con và bố mẹ không biết.
  testWidgets('SOS and location sharing survive rule changes and scrolling', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    Future<void> pump({bool paused = false, int apps = 0}) => tester.pumpWidget(
      MaterialApp(
        home: ChildHomeScreen(
          today: ChildToday(
            childName: 'An',
            paused: paused,
            allowance: DailyAllowance(
              limitMinutes: 120,
              usedMinutes: 5,
              apps: [
                for (var i = 0; i < apps; i++)
                  AppAllowance(
                    appName: 'App $i',
                    usedMinutes: 1,
                    limitMinutes: 30,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    Element element(Type type) =>
        tester.element(find.byType(type, skipOffstage: false));

    await pump();
    final sos = element(ChildSosButton);
    final sharing = element(ChildLocationSharing);

    await pump(paused: true);
    expect(sos.mounted && sharing.mounted, isTrue, reason: 'paused');

    await pump(apps: 12);
    expect(sos.mounted && sharing.mounted, isTrue, reason: 'app limits');

    await tester.ensureVisible(
      find.byType(ChildSosButton, skipOffstage: false),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(sos.mounted && sharing.mounted, isTrue, reason: 'scrolling');
  });

  testWidgets('shows a spinner until the provider has data', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ChildHomeScreen()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('tapping an exhausted app opens its lock screen', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.text('YouTube'));
    await tester.pumpAndSettle();

    expect(find.byType(LockScreen), findsOneWidget);
    expect(find.text('YouTube hết giờ rồi'), findsOneWidget);
  });
}
