import 'package:flutter/material.dart';

import '../../core/widgets/app_card.dart';
import 'pin_input.dart';
import 'security_settings.dart';

class ParentSecurityScreen extends StatefulWidget {
  const ParentSecurityScreen({super.key, required this.security});

  final SecuritySettings security;

  @override
  State<ParentSecurityScreen> createState() => _ParentSecurityScreenState();
}

class _ParentSecurityScreenState extends State<ParentSecurityScreen> {
  bool _changingFingerprint = false;

  Future<void> _changeFingerprint(bool enabled) async {
    setState(() => _changingFingerprint = true);
    final message = await widget.security.changeFingerprint(enabled);
    if (!mounted) return;
    setState(() => _changingFingerprint = false);
    if (message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final security = widget.security;
    return ListenableBuilder(
      listenable: security,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Bảo mật')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (security.isDemo) ...[
              Text(
                'Chế độ thử',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const Text(
                'Hãy dùng PIN mẫu. Cài đặt có hiệu lực trong phiên này.',
              ),
              const SizedBox(height: 16),
            ],
            AppCard(
              padding: const EdgeInsets.all(8),
              child: ListTile(
                leading: const Icon(Icons.pin_outlined),
                title: const Text('PIN phụ huynh'),
                subtitle: Text(
                  security.pinError ??
                      (security.pinLoading
                          ? 'Đang tải PIN…'
                          : security.hasPin
                          ? 'Đã đặt PIN cho cài đặt máy con'
                          : 'Cần PIN để mở cài đặt trên máy con'),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap:
                    security.canEditPin &&
                        !security.pinLoading &&
                        security.pinError == null
                    ? () => showDialog<void>(
                        context: context,
                        builder: (_) => _EditPinDialog(security: security),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.all(8),
              child: SwitchListTile(
                secondary: const Icon(Icons.fingerprint),
                title: const Text('Mở bằng vân tay'),
                subtitle: Text(
                  security.isDemo
                      ? 'Xác thực mô phỏng khi vào vai trò phụ huynh'
                      : security.canUseBiometrics
                      ? 'Dùng vân tay đã đăng ký trên thiết bị này'
                      : 'Chưa hỗ trợ mở khóa trên thiết bị này',
                ),
                value: security.fingerprintEnabled,
                onChanged: security.canUseBiometrics && !_changingFingerprint
                    ? _changeFingerprint
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditPinDialog extends StatefulWidget {
  const _EditPinDialog({required this.security});

  final SecuritySettings security;

  @override
  State<_EditPinDialog> createState() => _EditPinDialogState();
}

class _EditPinDialogState extends State<_EditPinDialog> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _pin = TextEditingController();
  final _confirmation = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _current.dispose();
    _pin.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_pin.text != _confirmation.text) {
      setState(() => _error = 'Hai mã PIN mới chưa khớp.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final message = await widget.security.savePin(
      _pin.text,
      currentPin: _current.text,
    );
    if (!mounted) return;
    if (message != null) {
      setState(() {
        _saving = false;
        _error = message;
      });
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final hasPin = widget.security.hasPin;
    return AlertDialog(
      title: Text(hasPin ? 'Đổi PIN' : 'Đặt PIN'),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasPin) ...[
              PinInput(controller: _current, label: 'PIN hiện tại'),
              const SizedBox(height: 12),
            ],
            PinInput(controller: _pin, label: 'PIN mới'),
            const SizedBox(height: 12),
            PinInput(controller: _confirmation, label: 'Nhập lại PIN mới'),
            if (_error case final message?) ...[
              const SizedBox(height: 10),
              Text(
                message,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Đang lưu…' : 'Lưu PIN'),
        ),
      ],
    );
  }
}
