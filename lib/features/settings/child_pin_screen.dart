import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../data/repositories/child_device_repository.dart';
import '../../data/repositories/firestore_child_device_repository.dart';
import '../../native/native_bridge.dart';
import '../dashboard/children_provider.dart';
import '../pairing/child_pairing_gate.dart';
import 'firestore_pin_store.dart';
import 'pin_input.dart';
import 'security_settings.dart';

/// The FR-17 entry point on the child's home screen.
class ChildSettingsEntry extends StatelessWidget {
  const ChildSettingsEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final demo = context.read<ChildrenProvider?>()?.security;
    final pairedChild = context.read<PairedChild?>();
    final usesFirestore =
        pairedChild != null &&
        context.read<ChildDeviceRepository?>()
            is FirestoreChildDeviceRepository;
    return TextButton.icon(
      onPressed: !usesFirestore && demo == null
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => Theme(
                  data: AppTheme.child(),
                  child: usesFirestore
                      ? ChangeNotifierProvider(
                          create: (_) => SecuritySettings(
                            isDemo: false,
                            pinStore: FirestorePinStore(),
                            childId: pairedChild.childId,
                          ),
                          builder: (context, _) => ChildPinScreen(
                            security: context.read<SecuritySettings>(),
                          ),
                        )
                      : ChildPinScreen(security: demo!),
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
  int? _unlockedRevision;
  bool _checking = false;
  String? _status;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _checkPin() async {
    if (!_form.currentState!.validate()) return;
    final pin = _pin.text;
    _pin.clear();
    setState(() {
      _checking = true;
      _status = null;
    });
    final revision = widget.security.pinRevision;
    final result = await widget.security.checkChildPin(pin);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _unlockedRevision = result == PinResult.accepted ? revision : null;
      _status = switch (result) {
        PinResult.accepted => null,
        PinResult.incorrect => 'PIN chưa đúng. Con thử lại nhé.',
        PinResult.locked => 'Đã nhập sai nhiều lần. Thử lại sau 30 giây.',
        PinResult.notSet => 'Bố mẹ chưa đặt PIN.',
        PinResult.unavailable =>
          'Không xác nhận được PIN. Kiểm tra kết nối rồi thử lại.',
      };
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.security,
    builder: (context, _) => _buildScreen(context),
  );

  Widget _buildScreen(BuildContext context) {
    final theme = Theme.of(context);
    final unlocked = _unlockedRevision == widget.security.pinRevision;
    final bridge = context.read<NativeBridge?>();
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
                  unlocked ? Icons.lock_open : Icons.lock_outline,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  unlocked ? 'Đã mở cài đặt' : 'Nhập PIN của bố mẹ',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (unlocked) ...[
                  const Text('Đã xác nhận PIN phụ huynh.'),
                  const SizedBox(height: 16),
                  if (!widget.security.isDemo && bridge != null)
                    TextButton.icon(
                      onPressed: () => bridge.openPermissionSettings(
                        PermissionType.notifications,
                      ),
                      icon: const Icon(Icons.notifications_outlined),
                      label: const Text('Cài đặt thông báo'),
                    ),
                  OutlinedButton(
                    onPressed: () => setState(() => _unlockedRevision = null),
                    child: const Text('Khóa lại'),
                  ),
                ] else if (widget.security.pinLoading)
                  const CircularProgressIndicator()
                else if (widget.security.pinError case final message?)
                  Text(message)
                else if (!widget.security.hasPin)
                  const Text('Bố mẹ chưa đặt PIN.')
                else ...[
                  const Text('Nhập mã PIN mà bố mẹ đã đặt.'),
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
                    onPressed: _checking ? null : _checkPin,
                    child: Text(_checking ? 'Đang xác nhận…' : 'Mở cài đặt'),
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
