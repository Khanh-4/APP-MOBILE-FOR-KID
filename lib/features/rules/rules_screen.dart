import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/child_profile.dart';
import '../../data/models/child_rules.dart';
import '../../data/repositories/rules_repository.dart';
import 'known_apps.dart';
import 'rules_provider.dart';

/// Đặt luật cho một con (màn 7 và 8 trong docs/06-screens.md; FR-07, FR-08;
/// người phụ trách: Hợp). Nhận [ChildProfile] qua arguments của route.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key, required this.child});

  final ChildProfile child;

  static Widget route(BuildContext context) {
    final child = ModalRoute.of(context)!.settings.arguments! as ChildProfile;
    return ChangeNotifierProvider(
      create: (_) => RulesProvider(
        repository: context.read<RulesRepository>(),
        childId: child.id,
      ),
      child: RulesScreen(child: child),
    );
  }

  static const dayLabels = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  static const minuteOptions = [15, 30, 45, 60, 90, 120, 150, 180, 240, 300];

  static String formatMinutes(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h == 0) return '$m phút';
    if (m == 0) return '$h giờ';
    return '$h giờ $m phút';
  }

  Future<void> _save(BuildContext context) async {
    final ok = await context.read<RulesProvider>().save();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Đã lưu. Máy của ${child.name} sẽ áp dụng ngay khi có mạng.'
              : context.read<RulesProvider>().errorMessage ?? 'Lưu thất bại.',
        ),
      ),
    );
  }

  /// Hỏi trước khi bỏ thay đổi chưa lưu.
  Future<bool> _confirmDiscard(BuildContext context) async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bỏ thay đổi?'),
        content: const Text('Các thay đổi chưa lưu sẽ mất.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Ở lại'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Bỏ thay đổi'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RulesProvider>();
    return PopScope(
      canPop: !state.isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmDiscard(context) && context.mounted) {
          context.read<RulesProvider>().discard();
          Navigator.pop(context);
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text('Luật của ${child.name}')),
        body: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  if (state.errorMessage != null) ...[
                    Text(
                      state.errorMessage!,
                      style: const TextStyle(color: AppColors.danger),
                    ),
                    const SizedBox(height: 12),
                  ],
                  _DailyLimitSection(rules: state.draft),
                  const SizedBox(height: 16),
                  _AppLimitSection(rules: state.draft),
                  const SizedBox(height: 16),
                  _BlockedSection(rules: state.draft),
                  const SizedBox(height: 16),
                  _ScheduleSection(rules: state.draft),
                  if (child.isPaired) ...[
                    const SizedBox(height: 16),
                    _DeviceSection(child: child),
                  ],
                ],
              ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: FilledButton(
            onPressed: state.isDirty && !state.isSaving
                ? () => _save(context)
                : null,
            child: state.isSaving
                ? const SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                : Text(state.isDirty ? 'Lưu luật' : 'Đã lưu'),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

/// Chọn số phút, hoặc "Không giới hạn" khi [allowNone].
class _MinutesDropdown extends StatelessWidget {
  const _MinutesDropdown({
    super.key,
    required this.value,
    required this.onChanged,
    this.allowNone = true,
  });

  final int? value;
  final ValueChanged<int?> onChanged;
  final bool allowNone;

  @override
  Widget build(BuildContext context) {
    final options = {...RulesScreen.minuteOptions, ?value}.toList()..sort();
    return DropdownButton<int?>(
      value: value,
      underline: const SizedBox.shrink(),
      onChanged: onChanged,
      items: [
        if (allowNone)
          const DropdownMenuItem<int?>(
            value: null,
            child: Text('Không giới hạn'),
          ),
        for (final m in options)
          DropdownMenuItem<int?>(
            value: m,
            child: Text(RulesScreen.formatMinutes(m)),
          ),
      ],
    );
  }
}

class _DailyLimitSection extends StatelessWidget {
  const _DailyLimitSection({required this.rules});

  final ChildRules rules;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<RulesProvider>();
    return _Section(
      icon: Icons.timer_outlined,
      title: 'Thời gian dùng mỗi ngày',
      subtitle: 'Tổng thời gian dùng máy, có thể khác nhau theo thứ.',
      children: [
        Row(
          children: [
            const Expanded(child: Text('Đặt chung cả tuần')),
            PopupMenuButton<int?>(
              tooltip: 'Đặt chung cả tuần',
              onSelected: provider.setDailyLimitForAllDays,
              itemBuilder: (_) => [
                const PopupMenuItem(value: null, child: Text('Không giới hạn')),
                for (final m in RulesScreen.minuteOptions)
                  PopupMenuItem(
                    value: m,
                    child: Text(RulesScreen.formatMinutes(m)),
                  ),
              ],
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Chọn',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        const Divider(),
        for (var day = 1; day <= 7; day++)
          Row(
            children: [
              SizedBox(
                width: 40,
                child: Text(
                  RulesScreen.dayLabels[day - 1],
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Spacer(),
              _MinutesDropdown(
                key: ValueKey('daily-$day'),
                value: rules.dailyLimitMin[day],
                onChanged: (m) => provider.setDailyLimit(day, m),
              ),
            ],
          ),
      ],
    );
  }
}

class _AppLimitSection extends StatelessWidget {
  const _AppLimitSection({required this.rules});

  final ChildRules rules;

  Future<void> _add(BuildContext context) async {
    final provider = context.read<RulesProvider>();
    final app = await showDialog<({String packageName, String name})>(
      context: context,
      builder: (_) => _AppPickerDialog(
        title: 'Giới hạn app nào?',
        exclude: rules.appLimits.keys.toSet(),
      ),
    );
    if (app == null) return;
    provider.setAppLimit(app.packageName, app.name, 60);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<RulesProvider>();
    final entries = rules.appLimits.entries.toList()
      ..sort((a, b) => rules.appName(a.key).compareTo(rules.appName(b.key)));
    return _Section(
      icon: Icons.apps,
      title: 'Giới hạn từng app',
      subtitle: 'Hết số phút trong ngày thì app đó bị khóa.',
      children: [
        for (final entry in entries)
          Row(
            children: [
              Expanded(child: Text(rules.appName(entry.key))),
              _MinutesDropdown(
                value: entry.value,
                allowNone: false,
                onChanged: (m) {
                  if (m != null) {
                    provider.setAppLimit(
                      entry.key,
                      rules.appName(entry.key),
                      m,
                    );
                  }
                },
              ),
              IconButton(
                tooltip: 'Bỏ giới hạn ${rules.appName(entry.key)}',
                icon: const Icon(Icons.close),
                onPressed: () => provider.removeAppLimit(entry.key),
              ),
            ],
          ),
        TextButton.icon(
          onPressed: () => _add(context),
          icon: const Icon(Icons.add),
          label: const Text('Thêm giới hạn app'),
        ),
      ],
    );
  }
}

class _BlockedSection extends StatelessWidget {
  const _BlockedSection({required this.rules});

  final ChildRules rules;

  Future<void> _add(BuildContext context) async {
    final provider = context.read<RulesProvider>();
    final app = await showDialog<({String packageName, String name})>(
      context: context,
      builder: (_) =>
          _AppPickerDialog(title: 'Chặn app nào?', exclude: rules.blockedApps),
    );
    if (app == null) return;
    provider.blockApp(app.packageName, app.name);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<RulesProvider>();
    final blocked = rules.blockedApps.toList()
      ..sort((a, b) => rules.appName(a).compareTo(rules.appName(b)));
    return _Section(
      icon: Icons.block,
      title: 'Chặn hẳn',
      subtitle: 'Con không mở được các app này.',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final pkg in blocked)
              InputChip(
                label: Text(rules.appName(pkg)),
                deleteButtonTooltipMessage: 'Bỏ chặn',
                onDeleted: () => provider.unblockApp(pkg),
              ),
          ],
        ),
        TextButton.icon(
          onPressed: () => _add(context),
          icon: const Icon(Icons.add),
          label: const Text('Chặn app'),
        ),
      ],
    );
  }
}

class _ScheduleSection extends StatelessWidget {
  const _ScheduleSection({required this.rules});

  final ChildRules rules;

  static String daysText(Set<int> days) {
    if (days.length == 7) return 'Hằng ngày';
    if (days.length == 5 && days.containsAll([1, 2, 3, 4, 5])) {
      return 'Thứ 2 – Thứ 6';
    }
    if (days.length == 2 && days.containsAll([6, 7])) return 'Cuối tuần';
    final sorted = days.toList()..sort();
    return sorted.map((d) => RulesScreen.dayLabels[d - 1]).join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<RulesProvider>();
    return _Section(
      icon: Icons.bedtime_outlined,
      title: 'Khung giờ cấm',
      subtitle: 'Trong khung giờ này máy của con bị khóa (giờ ngủ, giờ học).',
      children: [
        for (final (i, s) in rules.schedules.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(s.name.isEmpty ? 'Khung giờ ${i + 1}' : s.name),
            subtitle: Text(
              '${s.start} – ${s.end}${s.isOvernight ? ' (hôm sau)' : ''}'
              ' · ${daysText(s.days)}',
            ),
            onTap: () async {
              final edited = await showDialog<RuleSchedule>(
                context: context,
                builder: (_) => ScheduleDialog(initial: s),
              );
              if (edited != null) provider.updateSchedule(i, edited);
            },
            trailing: IconButton(
              tooltip: 'Xóa khung giờ',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => provider.removeSchedule(i),
            ),
          ),
        TextButton.icon(
          onPressed: () async {
            final created = await showDialog<RuleSchedule>(
              context: context,
              builder: (_) => const ScheduleDialog(),
            );
            if (created != null) provider.addSchedule(created);
          },
          icon: const Icon(Icons.add),
          label: const Text('Thêm khung giờ'),
        ),
      ],
    );
  }
}

/// Con đổi điện thoại hoặc cài lại app: liên kết máy mới vào hồ sơ đã có
/// (FR-03). Hồ sơ giữ nguyên id nên luật và thống kê cũ không mất.
class _DeviceSection extends StatelessWidget {
  const _DeviceSection({required this.child});

  final ChildProfile child;

  Future<void> _relink(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Liên kết máy khác?'),
        content: Text(
          'Máy mới quét mã xong sẽ thay cho máy đang liên kết. '
          'Luật và thống kê các ngày trước của ${child.name} vẫn giữ nguyên.'
          '\n\n'
          'Từ lúc đó máy cũ không nhận luật mới nữa. Nếu bạn thoát trước khi '
          'máy mới quét mã thì máy cũ vẫn liên kết như bình thường.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await Navigator.pushNamed(context, AppRoutes.pairChild, arguments: child);
  }

  @override
  Widget build(BuildContext context) {
    return _Section(
      icon: Icons.phone_android,
      title: 'Máy của con',
      subtitle: 'Con đổi điện thoại hoặc cài lại app thì liên kết lại ở đây.',
      children: [
        TextButton.icon(
          onPressed: () => _relink(context),
          icon: const Icon(Icons.qr_code_2),
          label: const Text('Liên kết máy khác'),
        ),
      ],
    );
  }
}

/// Chọn một app trong [KnownApps] hoặc nhập tên gói khác.
class _AppPickerDialog extends StatefulWidget {
  const _AppPickerDialog({required this.title, required this.exclude});

  final String title;
  final Set<String> exclude;

  @override
  State<_AppPickerDialog> createState() => _AppPickerDialogState();
}

class _AppPickerDialogState extends State<_AppPickerDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _package = TextEditingController();
  bool _custom = false;

  @override
  void dispose() {
    _name.dispose();
    _package.dispose();
    super.dispose();
  }

  void _submitCustom() {
    if (!_formKey.currentState!.validate()) return;
    final pkg = _package.text.trim();
    final name = _name.text.trim();
    Navigator.pop(context, (packageName: pkg, name: name.isEmpty ? pkg : name));
  }

  @override
  Widget build(BuildContext context) {
    final apps = KnownApps.all
        .where((a) => !widget.exclude.contains(a.packageName))
        .toList();
    return AlertDialog(
      title: Text(widget.title),
      contentPadding: const EdgeInsets.fromLTRB(8, 16, 8, 0),
      content: SizedBox(
        width: double.maxFinite,
        child: _custom
            ? Form(
                key: _formKey,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: _name,
                        decoration: const InputDecoration(
                          labelText: 'Tên app (để bạn dễ nhận ra)',
                        ),
                      ),
                      TextFormField(
                        controller: _package,
                        autocorrect: false,
                        decoration: const InputDecoration(
                          labelText: 'Tên gói',
                          hintText: 'com.example.game',
                        ),
                        validator: (v) {
                          final value = v?.trim() ?? '';
                          if (!KnownApps.isValidPackage(value)) {
                            return 'Tên gói không hợp lệ';
                          }
                          if (widget.exclude.contains(value)) {
                            return 'App này đã có trong danh sách';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final app in apps)
                    ListTile(
                      title: Text(app.name),
                      onTap: () => Navigator.pop(context, app),
                    ),
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('App khác...'),
                    onTap: () => setState(() => _custom = true),
                  ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        if (_custom)
          TextButton(onPressed: _submitCustom, child: const Text('Thêm')),
      ],
    );
  }
}

/// Tạo hoặc sửa một khung giờ cấm; trả về [RuleSchedule], hoặc `null` khi hủy.
class ScheduleDialog extends StatefulWidget {
  const ScheduleDialog({super.key, this.initial});

  final RuleSchedule? initial;

  @override
  State<ScheduleDialog> createState() => _ScheduleDialogState();
}

class _ScheduleDialogState extends State<ScheduleDialog> {
  late final _name = TextEditingController(
    text: widget.initial?.name ?? 'Giờ ngủ',
  );
  late Set<int> _days = {
    ...widget.initial?.days ?? {1, 2, 3, 4, 5, 6, 7},
  };
  late TimeOfDay _start = _parse(widget.initial?.start ?? '21:30');
  late TimeOfDay _end = _parse(widget.initial?.end ?? '06:30');
  String? _error;

  static TimeOfDay _parse(String hhmm) {
    final parts = hhmm.split(':');
    return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
  }

  static String _format(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pick(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() => isStart ? _start = picked : _end = picked);
  }

  void _save() {
    if (_days.isEmpty) {
      setState(() => _error = 'Chọn ít nhất một ngày');
      return;
    }
    if (_start == _end) {
      setState(() => _error = 'Giờ bắt đầu và kết thúc phải khác nhau');
      return;
    }
    Navigator.pop(
      context,
      RuleSchedule(
        name: _name.text.trim(),
        days: _days,
        start: _format(_start),
        end: _format(_end),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.initial == null ? 'Thêm khung giờ cấm' : 'Sửa khung giờ',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Tên'),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(true),
                    child: Text('Từ ${_format(_start)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _pick(false),
                    child: Text('Đến ${_format(_end)}'),
                  ),
                ),
              ],
            ),
            if (_end.hour * 60 + _end.minute < _start.hour * 60 + _start.minute)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Kéo qua nửa đêm, kết thúc vào sáng hôm sau.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ),
            const SizedBox(height: 16),
            const Text('Ngày bắt đầu'),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (var d = 1; d <= 7; d++)
                  FilterChip(
                    label: Text(RulesScreen.dayLabels[d - 1]),
                    selected: _days.contains(d),
                    onSelected: (on) => setState(() {
                      _days = {..._days};
                      on ? _days.add(d) : _days.remove(d);
                      _error = null;
                    }),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        TextButton(onPressed: _save, child: const Text('Lưu')),
      ],
    );
  }
}
