import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../data/repositories/child_device_repository.dart';
import '../../data/repositories/firestore_child_device_repository.dart';
import '../dashboard/children_provider.dart';
import '../pairing/child_pairing_gate.dart';
import 'firestore_child_sos.dart';

/// FR-14 entry point on the child's home screen.
class ChildSosButton extends StatefulWidget {
  const ChildSosButton({super.key, this.sender});

  final FirestoreChildSos? sender;

  @override
  State<ChildSosButton> createState() => _ChildSosButtonState();
}

class _ChildSosButtonState extends State<ChildSosButton> {
  String? _status;
  bool _failed = false;
  bool _sending = false;
  int _latestSend = 0;

  Future<void> _send() async {
    if (_sending) return;
    final child = context.read<PairedChild?>();
    if (child != null &&
        context.read<ChildDeviceRepository?>()
            is FirestoreChildDeviceRepository) {
      final send = ++_latestSend;
      setState(() {
        _sending = true;
        _failed = false;
        _status = null;
      });
      String message;
      var failed = false;
      try {
        final position = await (widget.sender ?? FirestoreChildSos()).send(
          child.childId,
          onQueued: () {
            if (!mounted || send != _latestSend) return;
            setState(() {
              _sending = false;
              _failed = true;
              _status =
                  'Chưa có mạng nên SOS chưa tới bố mẹ. '
                  'Máy sẽ tự gửi khi có mạng lại.';
            });
          },
        );
        message = position == null
            ? 'Đã gửi SOS. Chưa lấy được vị trí.'
            : 'Đã gửi SOS kèm vị trí.\nVị trí khi gửi: ${position.coordinates}';
      } catch (_) {
        failed = true;
        message = 'Chưa gửi được SOS. Kiểm tra kết nối rồi thử lại.';
      }
      // An earlier queued SOS can finish while a newer SOS is in progress.
      if (!mounted || send != _latestSend) return;
      setState(() {
        _sending = false;
        _failed = failed;
        _status = message;
      });
      return;
    }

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
          onPressed: isConnecting || _sending ? null : _send,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(60),
            backgroundColor: AppColors.sos,
            foregroundColor: AppColors.surface,
          ),
          icon: const Icon(Icons.warning_amber_rounded, size: 26),
          label: Text(_sending ? 'Đang gửi SOS…' : 'SOS · Báo bố mẹ ngay'),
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
