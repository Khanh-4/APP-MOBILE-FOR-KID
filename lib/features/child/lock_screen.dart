import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../domain/daily_allowance.dart';
import 'extra_time_request_form.dart';

/// Màn hình khi một ứng dụng hết giờ (FR-09, người phụ trách: Khánh).
///
/// Trên máy thật, lớp khóa đè lên app khác là overlay native (ADR-005);
/// màn hình Flutter này là phiên bản trong app và là mẫu cho overlay.
/// Giọng nhẹ nhàng, không dọa: trăng sao, lời nhắn và nút xin thêm giờ.
class LockScreen extends StatelessWidget {
  const LockScreen({super.key, required this.app});

  final AppAllowance app;

  @override
  Widget build(BuildContext context) {
    final minutes = app.limitMinutes ?? app.usedMinutes;
    return Scaffold(
      backgroundColor: AppColors.lockBackground,
      body: SafeArea(
        child: Stack(
          children: [
            const _Stars(),
            ListView(
              padding: const EdgeInsets.fromLTRB(22, 40, 22, 24),
              children: [
                const Center(child: _Moon()),
                const SizedBox(height: 20),
                Text(
                  '${app.appName} hết giờ rồi',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.surface,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Hôm nay con đã dùng đủ $minutes phút.\n'
                  'Ngày mai con dùng tiếp nhé!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    color: AppColors.lockTextMuted,
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.lockCard,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: const ExtraTimeRequestForm(dark: true),
                ),
                const SizedBox(height: 24),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.surface,
                    backgroundColor: const Color(0x1AFFFFFF),
                    side: BorderSide.none,
                  ),
                  child: const Text('Về màn hình chính'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Trăng lưỡi liềm: một hình tròn vàng bị hình tròn màu nền che một phần.
class _Moon extends StatelessWidget {
  const _Moon();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 120,
        child: ClipOval(
          child: Stack(
            children: [
              Container(color: AppColors.moon),
              Positioned(
                left: 34,
                top: -8,
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: const BoxDecoration(
                    color: AppColors.lockBackground,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars();

  static const _stars = [
    (left: 40.0, top: 30.0, size: 4.0),
    (left: 320.0, top: 80.0, size: 5.0),
    (left: 90.0, top: 170.0, size: 3.0),
    (left: 290.0, top: 10.0, size: 3.0),
  ];

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Stack(
        children: [
          for (final s in _stars)
            Positioned(
              left: s.left,
              top: s.top,
              child: Container(
                width: s.size,
                height: s.size,
                decoration: const BoxDecoration(
                  color: AppColors.star,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
