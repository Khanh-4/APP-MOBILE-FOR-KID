import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/domain/daily_allowance.dart';
import 'package:kidtime/features/child/extra_time_request_form.dart';
import 'package:kidtime/features/child/lock_screen.dart';

void main() {
  testWidgets('explains the limit and sends the chosen request', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    ExtraTimeRequestDraft? sent;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ExtraTimeRequestForm(onSubmitted: (d) => sent = d),
        ),
      ),
    );

    await tester.tap(find.text('60 phút'));
    await tester.tap(find.text('Làm bài tập'));
    await tester.tap(find.text('Gửi cho bố mẹ'));
    await tester.pump();

    expect(sent?.minutes, 60);
    expect(sent?.reason, 'Làm bài tập');
    expect(find.text('Đã gửi! Đang chờ bố mẹ…'), findsOneWidget);
  });

  testWidgets('lock screen names the app and its limit', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: LockScreen(
          app: AppAllowance(
            appName: 'YouTube',
            usedMinutes: 45,
            limitMinutes: 45,
          ),
        ),
      ),
    );

    expect(find.text('YouTube hết giờ rồi'), findsOneWidget);
    expect(find.textContaining('dùng đủ 45 phút'), findsOneWidget);
    expect(find.text('Về màn hình chính'), findsOneWidget);
  });
}
