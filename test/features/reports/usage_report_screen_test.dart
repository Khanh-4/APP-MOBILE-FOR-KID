import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/dashboard/child_usage_today.dart';
import 'package:kidtime/features/reports/usage_report.dart';
import 'package:kidtime/features/reports/usage_report_screen.dart';

void main() {
  testWidgets('compares seven-day periods and switches to usage by app', (
    tester,
  ) async {
    final report = UsageReport(
      through: DateTime(2026, 12, 17, 17),
      records: [
        UsageDay(date: DateTime(2026, 12, 10), totalMinutes: 20, apps: []),
        UsageDay(
          date: DateTime(2026, 12, 11, 7),
          totalMinutes: 30,
          apps: const [AppUsage(name: 'Chrome', minutes: 30)],
        ),
        UsageDay(
          date: DateTime(2026, 12, 17, 13),
          totalMinutes: 60,
          apps: const [
            AppUsage(name: 'Chrome', minutes: 40),
            AppUsage(name: 'YouTube', minutes: 20),
          ],
        ),
        UsageDay(date: DateTime(2026, 12, 18), totalMinutes: 90, apps: []),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: UsageReportScreen(childName: 'Bé An', report: report),
      ),
    );
    expect(find.text('Bé An'), findsOneWidget);
    expect(find.text('11/12 – 17/12'), findsOneWidget);
    expect(find.text('4/12 – 10/12'), findsOneWidget);
    expect(find.text('90 phút'), findsOneWidget);
    expect(find.text('20 phút'), findsOneWidget);
    expect(find.text('Tăng 70 phút so với 7 ngày trước'), findsOneWidget);
    expect(find.text('Thời gian theo ngày'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(5));

    await tester.tap(find.text('Theo ứng dụng'));
    await tester.pumpAndSettle();
    expect(find.text('Thời gian theo ứng dụng'), findsOneWidget);
    expect(find.text('Chrome'), findsOneWidget);
    expect(find.text('70 phút'), findsOneWidget);
    expect(find.text('YouTube'), findsOneWidget);
  });

  testWidgets('keeps missing data distinct from a recorded zero', (
    tester,
  ) async {
    final report = UsageReport(
      through: DateTime(2027, 1, 2),
      records: [
        UsageDay(date: DateTime(2026, 12, 30), totalMinutes: 0, apps: []),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: UsageReportScreen(childName: 'Bé Bình', report: report),
      ),
    );
    expect(find.text('27/12 – 2/1'), findsOneWidget);
    expect(find.text('0 phút'), findsOneWidget);
    expect(find.text('Chưa có dữ liệu'), findsOneWidget);
    expect(find.text('Chưa đủ dữ liệu để so sánh'), findsOneWidget);

    await tester.tap(find.text('Theo ứng dụng'));
    await tester.pumpAndSettle();
    expect(
      find.text('Chưa dùng ứng dụng nào trong 7 ngày này.'),
      findsOneWidget,
    );
  });
}
