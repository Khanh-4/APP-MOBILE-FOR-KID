import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import 'permission_setup_provider.dart';

/// Màn "Cấp quyền từng bước" trên máy con (màn 14 trong docs/06-screens.md,
/// FR-04; người phụ trách: Khánh). Mỗi quyền có lý do rõ ràng (NFR-08) và
/// một nút mở đúng chỗ cần bật. Hiện qua `ChildGate`, không có route riêng.
class PermissionSetupScreen extends StatelessWidget {
  const PermissionSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PermissionSetupProvider>();
    final steps = provider.steps;
    final total = steps.length;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
          children: [
            const Text(
              'Thiết lập máy của con',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Đã xong ${provider.grantedCount}/$total bước. '
              'Nhờ bố mẹ bật giúp các quyền dưới đây nhé.',
              style: const TextStyle(
                fontSize: 16,
                color: AppColors.childTextMuted,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: provider.grantedCount / total,
                minHeight: 8,
                color: AppColors.accent,
                backgroundColor: AppColors.childRingTrack,
              ),
            ),
            const SizedBox(height: 20),
            for (final step in steps) ...[
              _StepCard(
                step: step,
                granted: provider.isGranted(step),
                onGrant: () => provider.grant(step),
              ),
              const SizedBox(height: 12),
            ],
            if (provider.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  provider.errorMessage!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ),
            const SizedBox(height: 4),
            FilledButton(
              onPressed: provider.requiredGranted
                  ? provider.continueToHome
                  : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
              child: Text(
                provider.allGranted ? 'Bắt đầu' : 'Tiếp tục',
                style: const TextStyle(fontSize: 18),
              ),
            ),
            if (!provider.requiredGranted)
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Cần bật đủ các quyền "Bắt buộc" để tiếp tục.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.childTextMuted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    required this.step,
    required this.granted,
    required this.onGrant,
  });

  final PermissionStep step;
  final bool granted;
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    final info = _StepInfo.of(step);
    return AppCard(
      radius: 20,
      border: Border.all(
        color: granted ? AppColors.successBright : AppColors.accentBorder,
        width: 1.5,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            granted ? Icons.check_circle : info.icon,
            size: 32,
            color: granted ? AppColors.successBright : AppColors.accent,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      info.title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    _Badge(required: step.required),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  info.reason,
                  style: const TextStyle(color: AppColors.childTextMuted),
                ),
                const SizedBox(height: 10),
                if (granted)
                  const Text(
                    'Đã bật',
                    style: TextStyle(
                      color: AppColors.success,
                      fontWeight: FontWeight.w700,
                    ),
                  )
                else
                  OutlinedButton(
                    onPressed: onGrant,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    child: Text(info.action),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.required});

  final bool required;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: required ? AppColors.dangerSoft : AppColors.accentSoft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          required ? 'Bắt buộc' : 'Nên bật',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: required ? AppColors.dangerDeep : AppColors.accentDeep,
          ),
        ),
      ),
    );
  }
}

/// Chữ hiển thị cho từng bước: giải thích vì sao cần quyền (NFR-08).
class _StepInfo {
  const _StepInfo(this.icon, this.title, this.reason, this.action);

  final IconData icon;
  final String title;
  final String reason;
  final String action;

  static _StepInfo of(PermissionStep step) => switch (step) {
    PermissionStep.usage => const _StepInfo(
      Icons.query_stats,
      'Dữ liệu sử dụng',
      'Để đếm con đã dùng mỗi app bao lâu. Tìm KidTime trong danh sách rồi bật.',
      'Mở Cài đặt',
    ),
    PermissionStep.overlay => const _StepInfo(
      Icons.layers_outlined,
      'Hiển thị trên app khác',
      'Để hiện màn hình nghỉ ngơi khi hết giờ chơi.',
      'Mở Cài đặt',
    ),
    PermissionStep.notifications => const _StepInfo(
      Icons.notifications_outlined,
      'Thông báo',
      'Để nhắc con trước khi hết giờ và cho biết KidTime đang chạy.',
      'Cho phép',
    ),
    PermissionStep.battery => const _StepInfo(
      Icons.battery_charging_full,
      'Chạy nền',
      'Để máy không tự tắt KidTime khi tiết kiệm pin.',
      'Cho phép',
    ),
    PermissionStep.autostart => const _StepInfo(
      Icons.restart_alt,
      'Tự khởi động',
      'Để KidTime tự chạy lại sau khi tắt mở máy. Tìm KidTime trong danh sách rồi bật.',
      'Mở Cài đặt',
    ),
  };
}
