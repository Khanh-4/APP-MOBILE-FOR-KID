import 'package:flutter/material.dart';

import '../../core/widgets/app_card.dart';
import 'security_settings.dart';

/// Requires device authentication before opening a new parent session.
class ParentAccessGate extends StatefulWidget {
  const ParentAccessGate({
    super.key,
    required this.security,
    required this.child,
  });

  final SecuritySettings security;
  final Widget child;

  @override
  State<ParentAccessGate> createState() => _ParentAccessGateState();
}

class _ParentAccessGateState extends State<ParentAccessGate> {
  bool _unlocked = false;
  bool _checking = false;
  bool _failed = false;

  @override
  void didUpdateWidget(covariant ParentAccessGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.security != widget.security) {
      _unlocked = false;
      _checking = false;
      _failed = false;
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.security,
    builder: (context, _) {
      final security = widget.security;
      if (!security.biometricsReady) {
        return Scaffold(
          body: Center(
            child: security.biometricError == null
                ? const CircularProgressIndicator()
                : TextButton(
                    onPressed: security.loadBiometrics,
                    child: const Text('Thử tải lại cài đặt mở khóa'),
                  ),
          ),
        );
      }
      if (!security.fingerprintEnabled) _unlocked = true;
      if (_unlocked) return widget.child;
      return _lockedScreen(context);
    },
  );

  Widget _lockedScreen(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Xác thực phụ huynh')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.fingerprint,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  'Mở bằng vân tay',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.security.isDemo
                      ? 'Đây là màn xác thực mô phỏng.'
                      : 'Dùng vân tay đã đăng ký để mở KidTime.',
                ),
                if (_failed) const Text('Chưa xác thực được. Thử lại.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _checking ? null : () => _authenticate(true),
                  child: Text(
                    widget.security.isDemo
                        ? 'Thử xác thực vân tay'
                        : 'Xác thực vân tay',
                  ),
                ),
                if (!widget.security.isDemo)
                  TextButton(
                    onPressed: _checking ? null : () => _authenticate(false),
                    child: const Text('Dùng khóa màn hình Android'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _authenticate(bool biometricOnly) async {
    final security = widget.security;
    setState(() => _checking = true);
    final accepted = security.isDemo
        ? await _simulateAuthentication()
        : await security.authenticateParent(biometricOnly: biometricOnly);
    if (!mounted || widget.security != security) return;
    setState(() {
      _checking = false;
      _failed = !accepted;
      _unlocked = accepted;
    });
  }

  Future<bool> _simulateAuthentication() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Vân tay mô phỏng'),
            content: const Text('Chọn kết quả để thử luồng mở dashboard.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Mô phỏng thành công'),
              ),
            ],
          ),
        ) ??
        false;
  }
}
