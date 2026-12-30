import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/progress_ring.dart';
import '../../domain/daily_allowance.dart';
import '../location/child_sos_button.dart';
import '../location/child_location_sharing.dart';
import '../settings/child_pin_screen.dart';
import 'child_today.dart';
import 'child_today_provider.dart';
import 'extra_time_request_form.dart';
import 'lock_screen.dart';

/// Trang chính trên máy con (FR-05, FR-11, FR-13; người phụ trách: Khánh).
/// Chữ to, ít chữ, màu cam ấm. Dữ liệu lấy từ [ChildTodayProvider] (luật
/// trên Firestore + số phút native); test truyền thẳng [today].
class ChildHomeScreen extends StatelessWidget {
  const ChildHomeScreen({super.key, this.today});

  final ChildToday? today;

  @override
  Widget build(BuildContext context) {
    final today = this.today ?? context.watch<ChildTodayProvider?>()?.today;
    if (today == null) {
      return Theme(
        data: AppTheme.child(),
        child: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }
    final allowance = today.allowance;
    return Theme(
      data: AppTheme.child(),
      child: Scaffold(
        body: SafeArea(
          // Không dùng ListView: nó huỷ mục bị cuộn khuất, làm việc chia sẻ vị
          // trí (FR-13) dừng theo.
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Greeting(name: today.childName),
                const SizedBox(height: 20),
                if (today.paused) ...[
                  const _PausedBanner(),
                  const SizedBox(height: 14),
                ],
                _RemainingCard(
                  allowance: allowance,
                  hasDailyLimit: today.hasDailyLimit,
                ),
                const SizedBox(height: 14),
                for (final app in allowance.apps.where((a) => a.hasLimit)) ...[
                  _AppRow(app: app),
                  const SizedBox(height: 10),
                ],
                const SizedBox(height: 6),
                const _AskMoreButton(),
                const SizedBox(height: 12),
                // Cần key: biểu ngữ tạm dừng và các dòng app phía trên thêm bớt
                // theo luật, không có key thì hai mục này bị dựng lại.
                const ChildSosButton(key: ValueKey('sos')),
                const ChildLocationSharing(key: ValueKey('location')),
                const SizedBox(height: 18),
                const ChildSettingsEntry(),
                // Lối tắt cho nhóm kiểm tra UsageStats thật; bản release không có.
                if (kDebugMode)
                  TextButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(AppRoutes.usageSpike),
                    child: const Text('[Debug] Xem số phút thật'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.name});

  final String name;

  static const _weekdays = [
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];

  static String _today() {
    final now = DateTime.now();
    final dd = now.day.toString().padLeft(2, '0');
    final mm = now.month.toString().padLeft(2, '0');
    return '${_weekdays[now.weekday - 1]}, $dd/$mm';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _today(),
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.childTextMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Chào $name!',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.accent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppColors.surface,
            ),
          ),
        ),
      ],
    );
  }
}

/// Phụ huynh đang Tạm dừng: mọi app khác đều bị khoá, chỉ KidTime mở được.
class _PausedBanner extends StatelessWidget {
  const _PausedBanner();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: const Row(
        children: [
          Text('🌙', style: TextStyle(fontSize: 26)),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Bố mẹ đang tạm dừng máy',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _RemainingCard extends StatelessWidget {
  const _RemainingCard({required this.allowance, required this.hasDailyLimit});

  final DailyAllowance allowance;
  final bool hasDailyLimit;

  static String _duration(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m phút';
    return m == 0 ? '$h giờ' : '$h giờ $m phút';
  }

  @override
  Widget build(BuildContext context) {
    if (!hasDailyLimit) {
      return AppCard(
        radius: 32,
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
        child: Column(
          children: [
            Text(
              _duration(allowance.usedMinutes),
              style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Hôm nay con đã dùng. Bố mẹ chưa đặt giới hạn.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: AppColors.childTextMuted),
            ),
          ],
        ),
      );
    }
    return AppCard(
      radius: 32,
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
      child: Column(
        children: [
          Semantics(
            label: 'Còn ${allowance.remainingMinutes} phút hôm nay',
            excludeSemantics: true,
            child: ProgressRing(
              progress: allowance.remainingFraction,
              size: 200,
              strokeWidth: 22,
              color: AppColors.accent,
              trackColor: AppColors.childRingTrack,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${allowance.remainingMinutes}',
                    style: const TextStyle(
                      fontSize: 56,
                      height: 1,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'phút còn lại',
                    style: TextStyle(
                      fontSize: 16,
                      color: AppColors.childTextMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Hôm nay con được dùng ${_duration(allowance.totalMinutes)}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.childTextMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Một app có giới hạn riêng. Bấm vào app đã hết giờ sẽ mở màn khóa
/// (thay cho overlay native khi chạy demo trên máy chưa cấp quyền).
class _AppRow extends StatelessWidget {
  const _AppRow({required this.app});

  final AppAllowance app;

  @override
  Widget build(BuildContext context) {
    final remaining = app.remainingMinutes ?? 0;
    final low = remaining <= 5;
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => LockScreen(app: app))),
      child: Row(
        children: [
          Expanded(
            child: Text(
              app.appName,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: low ? AppColors.dangerSoft : AppColors.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              app.isExhausted ? 'hết giờ' : "còn $remaining'",
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: low ? AppColors.dangerDeep : AppColors.accentDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AskMoreButton extends StatelessWidget {
  const _AskMoreButton();

  void _openForm(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.childBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
        child: Theme(
          data: AppTheme.child(),
          child: const ExtraTimeRequestForm(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: () => _openForm(context),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(60),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        textStyle: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      icon: const Icon(Icons.timer_outlined, size: 24),
      label: const Text('Xin bố mẹ thêm giờ'),
    );
  }
}
