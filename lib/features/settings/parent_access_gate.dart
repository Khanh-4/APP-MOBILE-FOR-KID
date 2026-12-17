import 'package:flutter/material.dart';

import '../../core/widgets/app_card.dart';
import 'security_settings.dart';

/// Locks each new entry to the parent dashboard when the demo switch is on.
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
  late bool _unlocked;

  @override
  void initState() {
    super.initState();
    _unlocked = !widget.security.fingerprintEnabled;
  }

  @override
  void didUpdateWidget(covariant ParentAccessGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.security != widget.security) {
      _unlocked = !widget.security.fingerprintEnabled;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_unlocked) return widget.child;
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
                const Text('Đây là màn xác thực mô phỏng.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _authenticate,
                  child: const Text('Thử xác thực vân tay'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _authenticate() async {
    final accepted = await showDialog<bool>(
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
    );
    if (mounted && accepted == true) setState(() => _unlocked = true);
  }
}
