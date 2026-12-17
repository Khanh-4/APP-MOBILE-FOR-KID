import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../auth/role_selection_screen.dart';
import 'child_pairing_provider.dart';

/// Máy con quét QR trên máy bố mẹ (màn 13 trong docs/06-screens.md, FR-03;
/// người phụ trách: Hợp). Có ô gõ mã cho máy không có camera (emulator).
class PairingScanScreen extends StatefulWidget {
  const PairingScanScreen({super.key, this.scanner});

  /// Thay khung camera (test không có camera thật).
  final Widget? scanner;

  @override
  State<PairingScanScreen> createState() => _PairingScanScreenState();
}

class _PairingScanScreenState extends State<PairingScanScreen> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Mã gõ tay: ẩn bàn phím để con thấy kết quả bên trên.
  void _submitTyped() {
    FocusScope.of(context).unfocus();
    context.read<ChildPairingProvider>().submit(_code.text);
  }

  void _onDetect(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue;
      if (value != null) {
        context.read<ChildPairingProvider>().submit(value);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ChildPairingProvider>();
    return Theme(
      data: AppTheme.child(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Liên kết với máy bố mẹ')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              const Text(
                'Nhờ bố mẹ mở KidTime và bấm vào tên con để hiện mã QR. '
                'Sau đó đưa camera của máy này vào mã.',
                style: TextStyle(fontSize: 15, color: AppColors.childTextMuted),
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                child: SizedBox(
                  height: 280,
                  child:
                      state.isBusy || state.status == ChildPairingStatus.paired
                      ? _Status(status: state.status)
                      : widget.scanner ??
                            MobileScanner(
                              onDetect: _onDetect,
                              errorBuilder: (_, _) => const _CameraError(),
                            ),
                ),
              ),
              const SizedBox(height: 20),
              if (state.status == ChildPairingStatus.failed) ...[
                _ErrorBox(message: state.errorMessage ?? 'Có lỗi xảy ra.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: state.reset,
                  child: const Text('Thử lại'),
                ),
                const SizedBox(height: 20),
              ],
              const Text(
                'Hoặc nhập mã 6 ký tự',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _code,
                enabled: !state.isBusy,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                maxLength: 7,
                style: const TextStyle(fontSize: 22, letterSpacing: 4),
                decoration: const InputDecoration(
                  hintText: 'ABC 234',
                  counterText: '',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submitTyped(),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: state.isBusy ? null : _submitTyped,
                child: const Text('Liên kết'),
              ),
              const SizedBox(height: 24),
              // FR-02: chọn nhầm vai trò thì quay lại chọn (chỉ khi chưa liên kết).
              TextButton(
                onPressed: state.isBusy
                    ? null
                    : () => RoleSelectionScreen.changeRole(context),
                child: const Text('Đây là máy của bố mẹ? Đổi vai trò'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.status});

  final ChildPairingStatus status;

  @override
  Widget build(BuildContext context) {
    final text = switch (status) {
      ChildPairingStatus.connecting => 'Đang kết nối...',
      ChildPairingStatus.waitingParent =>
        'Đã quét mã.\nĐang chờ bố mẹ xác nhận...',
      _ => 'Đã liên kết!',
    };
    return ColoredBox(
      color: AppColors.accentSoft,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (status == ChildPairingStatus.paired)
              const Icon(Icons.check_circle, size: 56, color: AppColors.success)
            else
              const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: AppColors.accentSoft,
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Không mở được camera.\nHãy cho phép KidTime dùng camera, '
            'hoặc nhập mã ở bên dưới.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _ErrorBox extends StatelessWidget {
  const _ErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(message, style: const TextStyle(color: AppColors.dangerDeep)),
    );
  }
}
