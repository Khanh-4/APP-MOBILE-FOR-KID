import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import 'child_location_map.dart';
import 'child_location_provider.dart';
import 'sos_alert_card.dart';

class ChildLocationScreen extends StatefulWidget {
  const ChildLocationScreen({
    super.key,
    required this.childName,
    this.sosAlert,
  });

  final String childName;
  final SosAlert? sosAlert;

  @override
  State<ChildLocationScreen> createState() => _ChildLocationScreenState();
}

class _ChildLocationScreenState extends State<ChildLocationScreen> {
  ChildPosition? _selectedCenter;
  bool _savingZone = false;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ChildLocationProvider>();
    final position = state.position;
    final updatedAt = state.lastFix?.at.toLocal();
    final theme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sosAlert == null ? 'Vị trí' : 'Vị trí SOS'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Text(widget.childName, style: theme.headlineMedium),
          if (state.isDemo) Text('Vị trí mẫu', style: theme.bodySmall),
          if (state.hasError)
            const Text('Không tải được một số dữ liệu vị trí.'),
          const SizedBox(height: 16),
          if (widget.sosAlert case final alert?) ...[
            SosAlertCard(childName: widget.childName, alert: alert),
            if (alert.position case final sosPosition?) ...[
              const SizedBox(height: 16),
              SizedBox(
                height: 242,
                child: ChildLocationMap(
                  center: state.isDemo
                      ? ChildLocationProvider.demoCenter
                      : sosPosition,
                  position: sosPosition,
                  zones: state.zones,
                  selectedCenter: null,
                  onCenterSelected: null,
                  isSos: true,
                  liveTiles: state.usesFirestore,
                ),
              ),
            ],
          ] else if (position == null)
            const AppCard(child: Text('Chưa nhận được vị trí của máy con.'))
          else ...[
            SizedBox(
              height: 242,
              child: ChildLocationMap(
                center: state.isDemo
                    ? ChildLocationProvider.demoCenter
                    : position,
                position: position,
                zones: state.zones,
                selectedCenter: _selectedCenter,
                liveTiles: state.usesFirestore,
                onCenterSelected: (center) =>
                    setState(() => _selectedCenter = center),
              ),
            ),
            const SizedBox(height: 8),
            if (updatedAt != null) ...[
              Text('Vị trí gần nhất: ${position.coordinates}'),
              Text(
                'Cập nhật lúc ${TimeOfDay.fromDateTime(updatedAt).format(context)}'
                ' · ${updatedAt.day}/${updatedAt.month}/${updatedAt.year}',
                style: theme.bodySmall,
              ),
              const SizedBox(height: 8),
            ],
            Text(
              _selectedCenter == null
                  ? 'Chạm vào bản đồ để chọn tâm vùng an toàn.'
                  : 'Đã chọn tâm vùng an toàn.',
              style: theme.bodySmall,
            ),
            if (state.isDemo) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _moveDemo(state),
                icon: const Icon(Icons.directions_walk),
                label: const Text('Thử di chuyển'),
              ),
            ],
            const SizedBox(height: 20),
            Text('Vùng an toàn', style: theme.titleLarge),
            const SizedBox(height: 8),
            for (final zone in state.zones) ...[
              _SafeZoneCard(zone: zone, inside: zone.contains(position)),
              const SizedBox(height: 8),
            ],
            FilledButton.icon(
              onPressed: _savingZone
                  ? null
                  : () => _addZone(state, _selectedCenter ?? position),
              icon: const Icon(Icons.add),
              label: Text(_savingZone ? 'Đang lưu vùng…' : 'Thêm vùng an toàn'),
            ),
            const SizedBox(height: 20),
            Text('Lịch sử vào / ra vùng', style: theme.titleLarge),
            const SizedBox(height: 8),
            if (state.events.isEmpty)
              const AppCard(child: Text('Chưa có sự kiện vào hoặc ra vùng.'))
            else
              for (final event in state.events) ...[
                _LocationEventCard(childName: widget.childName, event: event),
                const SizedBox(height: 8),
              ],
          ],
        ],
      ),
    );
  }

  Future<void> _addZone(
    ChildLocationProvider state,
    ChildPosition center,
  ) async {
    final zone = await showDialog<SafeZone>(
      context: context,
      builder: (_) => _SafeZoneDialog(center: center),
    );
    if (!mounted || zone == null) return;
    setState(() => _savingZone = true);
    try {
      await state.addZone(zone);
      if (mounted) setState(() => _selectedCenter = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không lưu được vùng an toàn. Thử lại.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingZone = false);
    }
  }

  void _moveDemo(ChildLocationProvider state) {
    final previous = state.events.isEmpty ? null : state.events.first;
    state.moveDemoPosition();
    final latest = state.events.isEmpty ? null : state.events.first;
    if (latest == null || identical(previous, latest)) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(_eventText(widget.childName, latest))),
      );
  }
}

class _SafeZoneCard extends StatelessWidget {
  const _SafeZoneCard({required this.zone, required this.inside});

  final SafeZone zone;
  final bool inside;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(Icons.shield_outlined, color: AppColors.success),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(zone.name, style: theme.titleMedium),
                Text('Bán kính ${zone.radiusMeters} m', style: theme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              inside ? 'Trong vùng' : 'Ngoài vùng',
              style: theme.bodySmall?.copyWith(
                color: inside ? AppColors.success : AppColors.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LocationEventCard extends StatelessWidget {
  const _LocationEventCard({required this.childName, required this.event});

  final String childName;
  final SafeZoneEvent event;

  @override
  Widget build(BuildContext context) {
    final at = event.at.toLocal();
    final time = TimeOfDay.fromDateTime(at).format(context);
    final theme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
            event.entered ? Icons.login : Icons.logout,
            color: event.entered ? AppColors.success : AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_eventText(childName, event), style: theme.titleMedium),
                Text('$time · ${at.day}/${at.month}', style: theme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _eventText(String childName, SafeZoneEvent event) =>
    '$childName đã ${event.entered ? 'vào' : 'rời'} vùng ${event.zoneName}';

class _SafeZoneDialog extends StatefulWidget {
  const _SafeZoneDialog({required this.center});

  final ChildPosition center;

  @override
  State<_SafeZoneDialog> createState() => _SafeZoneDialogState();
}

class _SafeZoneDialogState extends State<_SafeZoneDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  int _radius = 200;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Thêm vùng an toàn'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Tên vùng',
                hintText: 'Ví dụ: Nhà',
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLength: 40,
              validator: (name) => name == null || name.trim().isEmpty
                  ? 'Nhập tên vùng an toàn'
                  : null,
            ),
            const SizedBox(height: 8),
            Text('Bán kính $_radius m'),
            Slider(
              value: _radius.toDouble(),
              min: 100,
              max: 500,
              divisions: 8,
              label: '$_radius m',
              onChanged: (value) => setState(() => _radius = value.round()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop(
              context,
              SafeZone(
                name: _name.text.trim(),
                center: widget.center,
                radiusMeters: _radius,
              ),
            );
          },
          child: const Text('Lưu vùng'),
        ),
      ],
    );
  }
}
