import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../dashboard/children_provider.dart';

/// FR-14 entry point on the child's home screen.
class ChildSosButton extends StatefulWidget {
  const ChildSosButton({super.key});

  @override
  State<ChildSosButton> createState() => _ChildSosButtonState();
}

class _ChildSosButtonState extends State<ChildSosButton> {
  String? _status;
  bool _failed = false;

  void _send() {
    final alert = context.read<ChildrenProvider?>()?.sendDemoSos();
    setState(() {
      _failed = alert == null;
      _status = switch (alert) {
        null => 'Chưa gửi được SOS. Kiểm tra kết nối với máy bố mẹ.',
        final sent =>
          sent.position == null
              ? 'Đã gửi SOS mẫu. Chưa có vị trí kèm theo.'
              : 'Đã gửi SOS mẫu kèm vị trí.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final isConnecting = context.watch<ChildrenProvider?>()?.isLoading ?? false;
    return Column(
      children: [
        FilledButton.icon(
          onPressed: isConnecting ? null : _send,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(60),
            backgroundColor: AppColors.sos,
            foregroundColor: AppColors.surface,
          ),
          icon: const Icon(Icons.warning_amber_rounded, size: 26),
          label: const Text('SOS · Báo bố mẹ ngay'),
        ),
        if (_status case final status?) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              status,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _failed ? AppColors.dangerDeep : AppColors.success,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
