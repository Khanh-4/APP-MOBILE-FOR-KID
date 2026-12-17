import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../data/local/device_store.dart';

/// Màn chọn vai trò khi mở app lần đầu (FR-02, người phụ trách: Hợp).
///
/// Vai trò được lưu trên máy ([DeviceStore]); lần sau mở app vào thẳng màn
/// của vai trò đó. Muốn đổi thì bấm "Đổi vai trò" ở màn đăng nhập (phụ
/// huynh) hoặc màn quét QR (máy con chưa liên kết).
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  /// Xóa vai trò đã lưu rồi quay về màn chọn vai trò.
  static Future<void> changeRole(BuildContext context) async {
    final navigator = Navigator.of(context);
    await context.read<DeviceStore>().clearRole();
    navigator.pushNamedAndRemoveUntil(AppRoutes.roleSelection, (_) => false);
  }

  Future<void> _choose(BuildContext context, DeviceRole role) async {
    final navigator = Navigator.of(context);
    await context.read<DeviceStore>().saveRole(role);
    // Thay hẳn màn này: nút Back không quay lại chọn vai trò nữa.
    navigator.pushReplacementNamed(
      role == DeviceRole.parent ? AppRoutes.parentHome : AppRoutes.childHome,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 56, 24, 24),
          children: [
            const _Logo(),
            const SizedBox(height: 20),
            const Text(
              'KidTime',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Cùng con dùng điện thoại\nvừa đủ, vui và an toàn',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                height: 1.5,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 48),
            const Text(
              'Ai đang dùng máy này?',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            _RoleCard(
              icon: Icons.family_restroom,
              title: 'Tôi là phụ huynh',
              subtitle: 'Đặt giới hạn, xem báo cáo, duyệt yêu cầu',
              background: AppColors.primary,
              iconBackground: const Color(0x33FFFFFF),
              foreground: AppColors.surface,
              mutedForeground: const Color(0xD9FFFFFF),
              onTap: () => _choose(context, DeviceRole.parent),
            ),
            const SizedBox(height: 12),
            _RoleCard(
              icon: Icons.smartphone,
              title: 'Đây là máy của con',
              subtitle: 'Quét mã QR từ máy bố mẹ để liên kết',
              background: AppColors.accentSoft,
              iconBackground: AppColors.accentBorder,
              foreground: AppColors.childText,
              mutedForeground: AppColors.accentDeep,
              onTap: () => _choose(context, DeviceRole.child),
            ),
            const SizedBox(height: 32),
            const Text(
              'Máy của con cần Android 8.0 trở lên.\n'
              'Máy phụ huynh dùng Android hoặc iPhone.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 112,
        height: 112,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(36),
        ),
        child: const Icon(
          Icons.timer_outlined,
          size: 64,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.background,
    required this.iconBackground,
    required this.foreground,
    required this.mutedForeground,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color background;
  final Color iconBackground;
  final Color foreground;
  final Color mutedForeground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(24);
    return Material(
      color: background,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, size: 28, color: foreground),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: foreground,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: mutedForeground),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: mutedForeground),
            ],
          ),
        ),
      ),
    );
  }
}
