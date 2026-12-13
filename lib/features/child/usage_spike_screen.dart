import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import 'usage_provider.dart';

/// Màn spike tuần 1 (người phụ trách: Khánh): hiện số phút THẬT đọc từ
/// UsageStats để kiểm tra phần native trên máy Android thật.
/// Sẽ được thay bằng dữ liệu thật trong [ChildHomeScreen] khi xong tuần 2.
class UsageSpikeScreen extends StatefulWidget {
  const UsageSpikeScreen({super.key});

  @override
  State<UsageSpikeScreen> createState() => _UsageSpikeScreenState();
}

class _UsageSpikeScreenState extends State<UsageSpikeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<UsageProvider>().refresh(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Người dùng vừa bật quyền trong Cài đặt rồi quay lại: đọc lại ngay.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<UsageProvider>().refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<UsageProvider>();
    return Theme(
      data: AppTheme.child(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Thời gian dùng (dữ liệu thật)'),
          actions: [
            IconButton(
              tooltip: 'Tải lại',
              onPressed: provider.isLoading ? null : provider.refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(child: _Body(provider: provider)),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.provider});

  final UsageProvider provider;

  @override
  Widget build(BuildContext context) {
    if (provider.hasUsagePermission == null && provider.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.hasUsagePermission == false) {
      return _PermissionRequest(onOpenSettings: provider.openUsageSettings);
    }
    final usage = provider.usage;
    if (usage == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            provider.errorMessage ?? 'Chưa có dữ liệu.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final apps = usage.appsByMinutesDesc;
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
      children: [
        _MonitoringSwitch(provider: provider),
        const SizedBox(height: 14),
        AppCard(
          radius: 28,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          child: Column(
            children: [
              Text(
                '${usage.totalMinutes}',
                style: const TextStyle(
                  fontSize: 56,
                  height: 1,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'phút đã dùng hôm nay',
                style: TextStyle(fontSize: 16, color: AppColors.childTextMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (apps.isEmpty)
          const Text('Hôm nay chưa dùng app nào.', textAlign: TextAlign.center),
        for (final app in apps) ...[
          AppCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    app.key,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  "${app.value}'",
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// Bật/tắt foreground service để thử trên máy thật (tuần 2).
class _MonitoringSwitch extends StatelessWidget {
  const _MonitoringSwitch({required this.provider});

  /// Hồ sơ con mẫu trong `FakeChildRepository`; sẽ thay bằng childId thật
  /// sau khi liên kết QR (FR-03, Hợp).
  static const _demoChildId = 'child-an';

  final UsageProvider provider;

  @override
  Widget build(BuildContext context) {
    final monitoring = provider.monitoring;
    final tick = monitoring.lastTickAt;
    final subtitle = monitoring.running
        ? 'Đang chạy nền · lần đo cuối: ${monitoring.lastTotalMinutes} phút'
              '${tick == null ? '' : ' lúc ${tick.hour}:${tick.minute.toString().padLeft(2, '0')}'}'
        : 'Tắt';
    return AppCard(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: SwitchListTile(
        title: const Text(
          'Giám sát nền',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(subtitle),
        value: monitoring.enabled,
        onChanged: (on) => on
            ? provider.startMonitoring(_demoChildId)
            : provider.stopMonitoring(),
      ),
    );
  }
}

/// Usage Access không xin được bằng hộp thoại: phải mở Cài đặt (FR-04).
class _PermissionRequest extends StatelessWidget {
  const _PermissionRequest({required this.onOpenSettings});

  final Future<void> Function() onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.query_stats, size: 64, color: AppColors.accent),
          const SizedBox(height: 16),
          const Text(
            'Cần bật "Quyền truy cập dữ liệu sử dụng" cho KidTime '
            'để đếm thời gian dùng app.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: onOpenSettings,
            child: const Text('Mở Cài đặt'),
          ),
        ],
      ),
    );
  }
}
