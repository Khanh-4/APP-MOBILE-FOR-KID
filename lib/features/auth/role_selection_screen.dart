import 'package:flutter/material.dart';

import '../../core/routes.dart';

/// Màn chọn vai trò khi mở app lần đầu (người phụ trách: Hợp).
/// Bản tạm: đi thẳng vào màn hình, chưa có đăng nhập (FR-01) và quét QR (FR-03).
class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'KidTime',
                style: textTheme.displaySmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Ai đang dùng máy này?',
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              FilledButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.parentHome),
                icon: const Icon(Icons.family_restroom),
                label: const Text('Tôi là phụ huynh'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () =>
                    Navigator.pushNamed(context, AppRoutes.childHome),
                icon: const Icon(Icons.child_care),
                label: const Text('Đây là máy của con'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
