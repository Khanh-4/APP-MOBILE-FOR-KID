import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kidtime/features/reports/usage_report.dart';
import 'package:kidtime/features/reports/usage_report_provider.dart';

void main() {
  UsageReport sampleReport(int minutes) => UsageReport(
    through: DateTime(2026, 12, 24),
    records: [
      UsageDay(
        date: DateTime(2026, 12, 24),
        totalMinutes: minutes,
        apps: const [],
      ),
    ],
  );

  test('transitions from loading to loaded data', () async {
    final controller = StreamController<UsageReport>();
    addTearDown(controller.close);

    final provider = UsageReportProvider(loadReport: () => controller.stream);
    addTearDown(provider.dispose);

    expect(provider.isLoading, isTrue);
    expect(provider.report, isNull);
    expect(provider.errorMessage, isNull);

    controller.add(sampleReport(45));
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.report?.current.totalMinutes, 45);
    expect(provider.errorMessage, isNull);
  });

  test('reports errors and recovers on retry', () async {
    final first = StreamController<UsageReport>();
    final second = StreamController<UsageReport>();
    addTearDown(first.close);
    addTearDown(second.close);
    var calls = 0;

    final provider = UsageReportProvider(
      loadReport: () => (++calls == 1 ? first : second).stream,
    );
    addTearDown(provider.dispose);

    first.addError(StateError('offline'));
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.report, isNull);
    expect(provider.errorMessage, isNotNull);

    provider.retry();
    expect(calls, 2);
    expect(provider.isLoading, isTrue);
    expect(provider.errorMessage, isNull);

    second.add(sampleReport(30));
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.report?.current.totalMinutes, 30);
    expect(provider.errorMessage, isNull);
  });

  test('keeps previous report when a later stream error happens', () async {
    final controller = StreamController<UsageReport>();
    addTearDown(controller.close);

    final provider = UsageReportProvider(loadReport: () => controller.stream);
    addTearDown(provider.dispose);

    controller.add(sampleReport(60));
    await pumpEventQueue();
    controller.addError(StateError('network lost'));
    await pumpEventQueue();

    expect(provider.isLoading, isFalse);
    expect(provider.report?.current.totalMinutes, 60);
    expect(provider.errorMessage, isNotNull);
  });
}
