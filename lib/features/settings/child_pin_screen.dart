import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../dashboard/children_provider.dart';
import 'pin_input.dart';
import 'security_settings.dart';

/// The FR-17 entry point on the child's home screen.
class ChildSettingsEntry extends StatelessWidget {
  const ChildSettingsEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final security = context.read<ChildrenProvider?>()?.security;
    return TextButton.icon(
      onPressed: security == null
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Theme(
                  data: AppTheme.child(),
                  child: ChildPinScreen(security: security),
                ),
              ),
            ),
      icon: const Icon(Icons.lock_outline, size: 18),
      label: const Text('Cài đặt cần mã PIN của bố mẹ'),
    );
  }
}

class ChildPinScreen extends StatefulWidget {
  const ChildPinScreen({super.key, required this.security});

  final SecuritySettings security;

  @override
  State<ChildPinScreen> createState() => _ChildPinScreenState();
}

class _ChildPinScreenState extends State<ChildPinScreen> {
  final _form = GlobalKey<FormState>();
  final _pin = TextEditingController();
  bool _unlocked = false;
  String? _status;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  void _checkPin() {
    if (!_form.currentState!.validate()) return;
    final result = widget.security.verifyPin(_pin.text);
    _pin.clear();
    setState(() {
      _unlocked = result == PinResult.accepted;
      _status = switch (result) {
        PinResult.accepted => null,
        PinResult.incorrect => 'PIN chưa đúng. Con thử lại nhé.',
        PinResult.locked => 'Đã nhập sai nhiều lần. Thử lại sau 30 giây.',
        PinResult.notSet => 'Bố mẹ chưa đặt PIN.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt máy con')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  _unlocked ? Icons.lock_open : Icons.lock_outline,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  _unlocked ? 'Đã mở cài đặt' : 'Nhập PIN của bố mẹ',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (_unlocked) ...[
                  const Text('Đã xác nhận PIN mẫu trong phiên này.'),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () => setState(() => _unlocked = false),
                    child: const Text('Khóa lại'),
                  ),
                ] else if (!widget.security.hasPin)
                  const Text('Bố mẹ chưa đặt PIN.')
                else ...[
                  const Text('Dùng PIN mẫu đã đặt ở chế độ phụ huynh.'),
                  const SizedBox(height: 16),
                  Form(
                    key: _form,
                    child: PinInput(controller: _pin, label: 'PIN phụ huynh'),
                  ),
                  if (_status case final status?) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        status,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _checkPin,
                    child: const Text('Mở cài đặt'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
