import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/data/models/child_profile.dart';
import 'package:kidtime/data/models/child_rules.dart';
import 'package:kidtime/data/repositories/rules_repository.dart';
import 'package:kidtime/features/rules/rules_provider.dart';
import 'package:kidtime/features/rules/rules_screen.dart';
import 'package:provider/provider.dart';

void main() {
  const child = ChildProfile(
    id: 'c1',
    parentUid: 'p1',
    name: 'Bé An',
    birthYear: 2016,
    deviceUid: 'd1',
  );

  // Màn dài: dùng màn hình cao để mọi mục đều được dựng.
  Future<FakeRulesRepository> pumpRules(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final repo = FakeRulesRepository();
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => RulesProvider(repository: repo, childId: child.id),
        child: const MaterialApp(home: RulesScreen(child: child)),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  testWidgets('sets a weekly limit, blocks an app and saves', (tester) async {
    final repo = await pumpRules(tester);
    expect(find.text('Đã lưu'), findsOneWidget);

    await tester.tap(find.text('Chọn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 giờ').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Chặn app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TikTok'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'TikTok'), findsOneWidget);

    await tester.tap(find.text('Lưu luật'));
    await tester.pumpAndSettle();

    final saved = repo.rulesOf('c1');
    expect(saved.dailyLimitMin, {for (var d = 1; d <= 7; d++) d: 120});
    expect(saved.blockedApps, {'com.zhiliaoapp.musically'});
    expect(find.textContaining('Đã lưu. Máy của Bé An'), findsOneWidget);
  });

  testWidgets('adds a bedtime schedule with the default values', (
    tester,
  ) async {
    final repo = await pumpRules(tester);

    await tester.tap(find.text('Thêm khung giờ'));
    await tester.pumpAndSettle();
    expect(find.text('Thêm khung giờ cấm'), findsOneWidget);
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();

    expect(find.textContaining('21:30 – 06:30 (hôm sau)'), findsOneWidget);
    expect(find.textContaining('Hằng ngày'), findsOneWidget);

    await tester.tap(find.text('Lưu luật'));
    await tester.pumpAndSettle();
    expect(
      repo.rulesOf('c1').schedules.single,
      const RuleSchedule(
        name: 'Giờ ngủ',
        days: {1, 2, 3, 4, 5, 6, 7},
        start: '21:30',
        end: '06:30',
      ),
    );
  });

  testWidgets('custom app needs a valid package name', (tester) async {
    await pumpRules(tester);

    await tester.tap(find.text('Thêm giới hạn app'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('App khác...'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tên gói'),
      'not a package',
    );
    await tester.tap(find.text('Thêm'));
    await tester.pump();
    expect(find.text('Tên gói không hợp lệ'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Tên gói'),
      'com.example.game',
    );
    await tester.tap(find.text('Thêm'));
    await tester.pumpAndSettle();

    expect(find.text('com.example.game'), findsOneWidget);
    expect(find.text('1 giờ'), findsOneWidget);
  });

  test('formats minutes in Vietnamese', () {
    expect(RulesScreen.formatMinutes(45), '45 phút');
    expect(RulesScreen.formatMinutes(60), '1 giờ');
    expect(RulesScreen.formatMinutes(90), '1 giờ 30 phút');
  });
}
