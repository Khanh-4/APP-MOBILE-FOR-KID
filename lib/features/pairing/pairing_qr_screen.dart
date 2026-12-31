import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/child_profile.dart';
import '../../data/repositories/pairing_repository.dart';
import '../auth/auth_state_provider.dart';
import 'parent_pairing_provider.dart';

/// Hiện mã QR để máy con quét (màn 5 trong docs/06-screens.md, FR-03;
/// người phụ trách: Hợp). Nhận [ChildProfile] qua arguments của route.
class PairingQrScreen extends StatelessWidget {
  const PairingQrScreen({super.key});

  static Widget route(BuildContext context) {
    final child = ModalRoute.of(context)!.settings.arguments! as ChildProfile;
    return ChangeNotifierProvider(
      create: (_) => ParentPairingProvider(
        repository: context.read<PairingRepository>(),
        child: child,
        parentUid: context.read<AuthStateProvider>().user!.uid,
      )..start(),
      child: const PairingQrScreen(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ParentPairingProvider>();
    return Scaffold(
      appBar: AppBar(title: Text('Liên kết máy của ${state.child.name}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            switch (state.status) {
              ParentPairingStatus.creating ||
              ParentPairingStatus.completing => const _Busy(),
              ParentPairingStatus.waiting => _QrCard(state: state),
              ParentPairingStatus.paired => _Paired(state: state),
              ParentPairingStatus.expired => _Retry(
                icon: Icons.timer_off_outlined,
                message: 'Mã đã hết hạn.',
                onRetry: state.start,
              ),
              ParentPairingStatus.failed => _Retry(
                icon: Icons.wifi_off,
                message: state.errorMessage ?? 'Có lỗi xảy ra.',
                onRetry: state.start,
              ),
            },
          ],
        ),
      ),
    );
  }
}

class _QrCard extends StatelessWidget {
  const _QrCard({required this.state});

  final ParentPairingProvider state;

  @override
  Widget build(BuildContext context) {
    final code = state.code!;
    final left = state.timeLeft;
    final mm = left.inMinutes.toString().padLeft(2, '0');
    final ss = (left.inSeconds % 60).toString().padLeft(2, '0');
    return Column(
      children: [
        const Text(
          'Trên máy của con, mở KidTime, chọn "Đây là máy của con" '
          'rồi quét mã này.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: AppColors.textMuted),
        ),
        const SizedBox(height: 20),
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              QrImageView(
                data: code.qrData,
                size: 220,
                backgroundColor: AppColors.surface,
                semanticsLabel: 'Mã QR liên kết',
              ),
              const SizedBox(height: 12),
              const Text(
                'Hoặc nhập mã',
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 4),
              SelectableText(
                '${code.code.substring(0, 3)} ${code.code.substring(3)}',
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Mã hết hạn sau $mm:$ss',
          style: const TextStyle(color: AppColors.textMuted),
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 10),
            Text('Đang chờ máy của con quét mã...'),
          ],
        ),
      ],
    );
  }
}

class _Paired extends StatelessWidget {
  const _Paired({required this.state});

  final ParentPairingProvider state;

  @override
  Widget build(BuildContext context) {
    final device = state.pairedDeviceName;
    return Column(
      children: [
        const SizedBox(height: 24),
        const CircleAvatar(
          radius: 44,
          backgroundColor: AppColors.successSoft,
          child: Icon(Icons.check, size: 48, color: AppColors.success),
        ),
        const SizedBox(height: 20),
        Text(
          'Đã liên kết máy của ${state.child.name}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        if (device != null) ...[
          const SizedBox(height: 6),
          Text(device, style: const TextStyle(color: AppColors.textMuted)),
        ],
        const SizedBox(height: 32),
        // Liên kết lại thì màn Luật đã ở ngay bên dưới, chỉ cần quay về.
        if (state.child.isPaired)
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Xong'),
          )
        else ...[
          FilledButton(
            onPressed: () => Navigator.pushReplacementNamed(
              context,
              AppRoutes.childRules,
              arguments: state.pairedChild,
            ),
            child: const Text('Đặt luật cho con'),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Về trang chính'),
          ),
        ],
      ],
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry({
    required this.icon,
    required this.message,
    required this.onRetry,
  });

  final IconData icon;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 40),
        Icon(icon, size: 56, color: AppColors.textMuted),
        const SizedBox(height: 16),
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(onPressed: onRetry, child: const Text('Tạo mã mới')),
      ],
    );
  }
}

class _Busy extends StatelessWidget {
  const _Busy();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 80),
      child: Center(child: CircularProgressIndicator()),
    );
  }
}
