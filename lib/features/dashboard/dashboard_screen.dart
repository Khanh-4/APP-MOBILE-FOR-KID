import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/child_profile.dart';
import '../auth/auth_state_provider.dart';
import '../location/child_location_provider.dart';
import '../location/child_location_screen.dart';
import '../location/sos_alert_card.dart';
import '../pairing/child_avatars.dart';
import '../reports/usage_report.dart';
import '../reports/usage_report_screen.dart';
import '../requests/requests_button.dart';
import '../requests/requests_provider.dart';
import '../settings/parent_access_gate.dart';
import '../settings/parent_notifications_screen.dart';
import '../settings/parent_security_screen.dart';
import 'child_usage_today.dart';
import 'children_provider.dart';

/// Dashboard phụ huynh (FR-06, người phụ trách: Trân).
/// Bản mẫu: danh sách con + nút Tạm dừng (FR-10) để minh họa luồng
/// Repository → Provider → UI cho cả nhóm. Giao diện theo canvas
/// "Trang chủ phụ huynh", gồm thông tin máy và số liệu sử dụng hôm nay.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  RequestsProvider? _requests;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final requests = context.read<RequestsProvider?>();
    if (identical(_requests, requests)) return;
    _requests?.removeListener(_recordRequests);
    _requests = requests;
    requests?.addListener(_recordRequests);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _recordRequests();
    });
  }

  void _recordRequests() {
    final requests = _requests;
    if (requests == null) return;
    final inbox = context.read<ChildrenProvider>().notifications;
    for (final item in requests.pending) {
      inbox.recordRequest(item.request, item.child.name);
    }
  }

  @override
  void dispose() {
    _requests?.removeListener(_recordRequests);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ChildrenProvider>();
    return ParentAccessGate(
      security: state.security,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 76,
          titleSpacing: 16,
          actions: [
            ListenableBuilder(
              listenable: state.notifications,
              builder: (context, _) {
                final unread = state.notifications.unreadCount;
                return IconButton(
                  tooltip: 'Thông báo',
                  icon: Badge.count(
                    count: unread,
                    isLabelVisible: unread > 0,
                    child: const Icon(Icons.inbox_outlined),
                  ),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ParentNotificationsScreen(inbox: state.notifications),
                    ),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Bảo mật',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ParentSecurityScreen(security: state.security),
                ),
              ),
            ),
            // FR-11, FR-12 (Hợp): yêu cầu của con đang chờ duyệt.
            const RequestsButton(),
            // FR-01 (Hợp): đăng xuất; ParentGate tự quay về màn đăng nhập.
            IconButton(
              tooltip: 'Đăng xuất',
              icon: const Icon(Icons.logout),
              onPressed: () => context.read<AuthStateProvider>().signOut(),
            ),
            const SizedBox(width: 4),
          ],
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Xin chào',
                style: TextStyle(fontSize: 14, color: AppColors.textMuted),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Các con của bạn',
                  maxLines: 1,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.usesDemoUsage)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text(
                  'Dữ liệu mẫu',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            Expanded(
              child: ListenableBuilder(
                listenable: state.notifications,
                builder: (context, _) => _buildBody(state),
              ),
            ),
          ],
        ),
        // FR-03 (Hợp): thêm hồ sơ con rồi liên kết máy bằng QR.
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.pushNamed(context, AppRoutes.addChild),
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('Thêm con'),
        ),
      ),
    );
  }

  Widget _buildBody(ChildrenProvider state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = state.errorMessage;
    if (error != null && state.children.isEmpty) {
      return Center(child: Text(error));
    }
    if (state.children.isEmpty) {
      return const Center(child: Text('Chưa có con nào. Thêm con để bắt đầu.'));
    }
    final alerts = [
      for (final child in state.children)
        if (state.sosFor(child.id) case final alert?)
          (child: child, alert: alert),
    ]..sort((a, b) => b.alert.sentAt.compareTo(a.alert.sentAt));
    return ListView.separated(
      // Chừa chỗ cho nút "Thêm con" nổi ở góc dưới.
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      itemCount: alerts.length + state.children.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) {
        if (i < alerts.length) {
          final (:child, :alert) = alerts[i];
          return SosAlertCard(
            childName: child.name,
            alert: alert,
            onViewLocation: alert.position == null
                ? null
                : () => _openLocation(context, child, alert),
          );
        }
        final child = state.children[i - alerts.length];
        return _ChildCard(
          child: child,
          usageToday: state.usageTodayFor(child.id),
          usageStatusMessage: state.usageStatusMessageFor(child.id),
          usesDemoUsage: state.usesDemoUsage,
        );
      },
    );
  }
}

void _openLocation(
  BuildContext context,
  ChildProfile child, [
  SosAlert? alert,
]) {
  final location = context.read<ChildrenProvider>().locationFor(child.id);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ChangeNotifierProvider.value(
        value: location,
        child: ChildLocationScreen(childName: child.name, sosAlert: alert),
      ),
    ),
  );
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({
    required this.child,
    required this.usageToday,
    required this.usageStatusMessage,
    required this.usesDemoUsage,
  });

  final ChildProfile child;
  final ChildUsageToday? usageToday;
  final String? usageStatusMessage;
  final bool usesDemoUsage;

  @override
  Widget build(BuildContext context) {
    final paired = child.isPaired;
    final battery = child.batteryLevel;
    final batteryLabel = battery == null ? 'Chưa có mức pin' : 'Pin $battery%';
    final subtitle = paired
        ? '${child.deviceName} · $batteryLabel'
        : 'Chưa liên kết máy';
    final lastSeen = child.lastSeen?.toLocal();
    return AppCard(
      // Hợp (FR-03, FR-07): chưa liên kết thì hiện mã QR, rồi thì đặt luật.
      onTap: () => Navigator.pushNamed(
        context,
        paired ? AppRoutes.childRules : AppRoutes.pairChild,
        arguments: child,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Hợp (FR-03): avatar đã chọn, hoặc chữ cái đầu của tên.
              ChildAvatar(child: child),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      child.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (paired)
                Tooltip(
                  message: 'Tạm dừng',
                  child: Switch(
                    value: child.paused,
                    onChanged: (_) =>
                        context.read<ChildrenProvider>().togglePause(child),
                  ),
                ),
            ],
          ),
          if (paired) ...[
            const SizedBox(height: 8),
            Text(
              lastSeen == null
                  ? 'Lần online cuối: chưa có dữ liệu'
                  : 'Lần online cuối: ${_formatLastSeen(lastSeen)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const Divider(height: 28),
            if (usageStatusMessage case final message?)
              Text(message)
            else
              _TodayUsage(usage: usageToday),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _openReport(context),
              icon: const Icon(Icons.bar_chart_rounded),
              label: const Text('Xem thống kê'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => _openLocation(context, child),
              icon: const Icon(Icons.location_on_outlined),
              label: const Text('Xem vị trí'),
            ),
          ],
        ],
      ),
    );
  }

  void _openReport(BuildContext context) {
    final reportLoader = context.read<ChildrenProvider>().reportLoaderFor(
      child.id,
    );
    if (reportLoader != null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LiveUsageReportScreen(
            childName: child.name,
            loadReport: reportLoader,
          ),
        ),
      );
      return;
    }
    final today = DateTime.now();
    final usage = usageToday;
    final report = usesDemoUsage && usage != null
        ? UsageReport.demo(
            through: today,
            todayApps: usage.apps,
            todayMinutes: usage.totalMinutes,
          )
        : UsageReport(
            through: today,
            records: [
              if (usage != null)
                UsageDay(
                  date: today,
                  totalMinutes: usage.totalMinutes,
                  apps: usage.apps,
                ),
            ],
          );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UsageReportScreen(
          childName: child.name,
          report: report,
          isDemo: usesDemoUsage,
        ),
      ),
    );
  }

  String _formatLastSeen(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute · $day/$month/${value.year}';
  }
}

class _TodayUsage extends StatelessWidget {
  const _TodayUsage({required this.usage});

  final ChildUsageToday? usage;

  @override
  Widget build(BuildContext context) {
    final today = usage;
    if (today == null) return const Text('Chưa có dữ liệu sử dụng hôm nay');

    final apps = today.topApps;
    final remaining = today.remainingMinutes;
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 28,
          runSpacing: 12,
          children: [
            _UsageValue(
              label: 'Đã dùng hôm nay',
              value: '${today.totalMinutes} phút',
            ),
            _UsageValue(
              label: 'Còn lại',
              value: remaining == null
                  ? 'Chưa đặt giới hạn'
                  : '$remaining phút',
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Ứng dụng dùng nhiều nhất', style: theme.titleMedium),
        const SizedBox(height: 6),
        if (apps.isEmpty) const Text('Chưa dùng ứng dụng nào hôm nay'),
        for (final app in apps)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(child: Text(app.name)),
                const SizedBox(width: 12),
                Text('${app.minutes} phút', style: theme.bodySmall),
              ],
            ),
          ),
      ],
    );
  }
}

class _UsageValue extends StatelessWidget {
  const _UsageValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.bodySmall),
        Text(value, style: theme.titleLarge),
      ],
    );
  }
}
