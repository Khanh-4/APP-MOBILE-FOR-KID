import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../dashboard/child_usage_today.dart';
import 'usage_report.dart';
import 'usage_report_provider.dart';

/// Live wrapper that reads a child's 14-day report stream via Provider (FR-15).
class LiveUsageReportScreen extends StatelessWidget {
  const LiveUsageReportScreen({
    super.key,
    required this.childName,
    required this.loadReport,
  });

  final String childName;
  final Stream<UsageReport> Function() loadReport;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => UsageReportProvider(loadReport: loadReport),
      child: Consumer<UsageReportProvider>(
        builder: (_, state, _) => UsageReportScreen(
          childName: childName,
          report: state.report,
          isLoading: state.isLoading,
          errorMessage: state.errorMessage,
          onRetry: state.retry,
        ),
      ),
    );
  }
}

class UsageReportScreen extends StatelessWidget {
  const UsageReportScreen({
    super.key,
    required this.childName,
    this.report,
    this.isDemo = false,
    this.isLoading = false,
    this.errorMessage,
    this.onRetry,
  });

  final String childName;
  final UsageReport? report;
  final bool isDemo;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Thống kê'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Theo ngày'),
              Tab(text: 'Theo ứng dụng'),
            ],
          ),
        ),
        body: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final loaded = report;
    final error = errorMessage;
    if (loaded == null && isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 12),
            Text('Đang tải dữ liệu thống kê…'),
          ],
        ),
      );
    }
    if (loaded == null && error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              if (onRetry != null) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử lại'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    final activeReport =
        loaded ?? UsageReport(through: DateTime.now(), records: const []);
    final current = activeReport.current;
    final apps = current.apps;
    return TabBarView(
      children: [
        _ReportTab(
          key: const PageStorageKey('usage-by-day'),
          childName: childName,
          report: activeReport,
          isDemo: isDemo,
          errorMessage: error,
          onRetry: onRetry,
          content: _DailyChart(week: current),
        ),
        _ReportTab(
          key: const PageStorageKey('usage-by-app'),
          childName: childName,
          report: activeReport,
          isDemo: isDemo,
          errorMessage: error,
          onRetry: onRetry,
          content: apps.isEmpty
              ? AppCard(
                  child: Text(
                    current.hasData
                        ? 'Chưa dùng ứng dụng nào trong 7 ngày này.'
                        : 'Chưa có dữ liệu ứng dụng trong 7 ngày này.',
                  ),
                )
              : _AppChart(apps: apps, maxMinutes: apps.first.minutes),
        ),
      ],
    );
  }
}

class _ReportTab extends StatelessWidget {
  const _ReportTab({
    super.key,
    required this.childName,
    required this.report,
    required this.isDemo,
    this.errorMessage,
    this.onRetry,
    required this.content,
  });

  final String childName;
  final UsageReport report;
  final bool isDemo;
  final String? errorMessage;
  final VoidCallback? onRetry;
  final Widget content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final current = report.current;
    final previous = report.previous;
    final change = report.changeMinutes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Text(childName, style: theme.headlineMedium),
        if (isDemo) Text('Dữ liệu mẫu', style: theme.bodySmall),
        if (errorMessage case final message?) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Row(
              children: [
                Expanded(child: Text(message)),
                if (onRetry != null)
                  TextButton(onPressed: onRetry, child: const Text('Thử lại')),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 24,
                runSpacing: 16,
                children: [
                  _WeekTotal(label: '7 ngày gần nhất', week: current),
                  _WeekTotal(label: '7 ngày trước đó', week: previous),
                ],
              ),
              const Divider(height: 28),
              Text(switch (change) {
                null => 'Chưa đủ dữ liệu để so sánh',
                0 => 'Bằng 7 ngày trước đó',
                > 0 => 'Tăng $change phút so với 7 ngày trước',
                _ => 'Giảm ${-change} phút so với 7 ngày trước',
              }),
            ],
          ),
        ),
        const SizedBox(height: 16),
        content,
      ],
    );
  }
}

class _WeekTotal extends StatelessWidget {
  const _WeekTotal({required this.label, required this.week});

  final String label;
  final UsageWeek week;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.titleMedium),
        Text(
          '${_dayMonth(week.start)} – ${_dayMonth(week.dateAt(6))}',
          style: theme.bodySmall,
        ),
        const SizedBox(height: 4),
        Text(
          week.hasData ? '${week.totalMinutes} phút' : 'Chưa có dữ liệu',
          style: theme.titleLarge,
        ),
      ],
    );
  }
}

class _DailyChart extends StatelessWidget {
  const _DailyChart({required this.week});

  final UsageWeek week;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final maxMinutes = week.days.fold<int>(1, (max, day) {
      final minutes = day?.totalMinutes ?? 0;
      return minutes > max ? minutes : max;
    });
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Thời gian theo ngày', style: theme.titleLarge),
          const SizedBox(height: 4),
          if (week.hasData) ...[
            Text('Đơn vị: phút', style: theme.bodySmall),
            const SizedBox(height: 16),
            Row(
              children: [
                for (var i = 0; i < week.days.length; i++)
                  Expanded(
                    child: _DayBar(
                      date: week.dateAt(i),
                      minutes: week.days[i]?.totalMinutes,
                      maxMinutes: maxMinutes,
                      isLastDay: i == week.days.length - 1,
                    ),
                  ),
              ],
            ),
          ] else
            const Text('Chưa có dữ liệu sử dụng trong 7 ngày này.'),
        ],
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  const _DayBar({
    required this.date,
    required this.minutes,
    required this.maxMinutes,
    required this.isLastDay,
  });

  final DateTime date;
  final int? minutes;
  final int maxMinutes;
  final bool isLastDay;

  @override
  Widget build(BuildContext context) {
    final dayLabel = _dayMonth(date);
    final value = minutes;
    final description = value == null ? 'Chưa có dữ liệu' : '$value phút';
    final small = Theme.of(context).textTheme.bodySmall;
    return Semantics(
      label: 'Ngày $dayLabel. $description',
      child: ExcludeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(
            children: [
              SizedBox(
                height: 122,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 23,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(value?.toString() ?? '—', style: small),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 22,
                      height: value == null ? 3 : 3 + 88 * value / maxMinutes,
                      decoration: BoxDecoration(
                        color: value == null
                            ? AppColors.track
                            : isLastDay
                            ? AppColors.primary
                            : AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(dayLabel, style: small),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppChart extends StatelessWidget {
  const _AppChart({required this.apps, required this.maxMinutes});

  final List<AppUsage> apps;
  final int maxMinutes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Thời gian theo ứng dụng', style: theme.titleLarge),
          for (final app in apps) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text(app.name, style: theme.titleMedium)),
                const SizedBox(width: 8),
                Text('${app.minutes} phút', style: theme.bodyMedium),
              ],
            ),
            const SizedBox(height: 6),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: app.minutes / maxMinutes,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: AppColors.track,
                color: AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _dayMonth(DateTime date) => '${date.day}/${date.month}';
