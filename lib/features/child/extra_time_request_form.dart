import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../requests/child_request_sender.dart';

/// Nội dung một yêu cầu xin thêm giờ (FR-11) trước khi gửi.
class ExtraTimeRequestDraft {
  const ExtraTimeRequestDraft({required this.minutes, required this.reason});

  final int minutes;
  final String reason;
}

/// Form xin thêm giờ: chọn số phút, chọn lý do, gửi. Sau khi gửi hiện trạng
/// thái "đang chờ". Dùng ở màn khóa ([dark] = true) và ở trang chính máy con.
///
/// Việc ghi yêu cầu lên Firestore do [onSubmitted] đảm nhận; bỏ trống thì
/// form dùng `ChildRequestSender` của module yêu cầu (Hợp).
class ExtraTimeRequestForm extends StatefulWidget {
  const ExtraTimeRequestForm({super.key, this.dark = false, this.onSubmitted});

  static const minuteOptions = [15, 30, 60];
  static const reasonOptions = [
    'Làm bài tập',
    'Xem nốt bài học',
    'Gọi cho bạn',
  ];

  final bool dark;
  final ValueChanged<ExtraTimeRequestDraft>? onSubmitted;

  @override
  State<ExtraTimeRequestForm> createState() => _ExtraTimeRequestFormState();
}

class _ExtraTimeRequestFormState extends State<ExtraTimeRequestForm> {
  int _minutes = ExtraTimeRequestForm.minuteOptions.first;
  String _reason = ExtraTimeRequestForm.reasonOptions[1];
  bool _sent = false;

  Color get _fg => widget.dark ? AppColors.surface : AppColors.childText;
  Color get _muted =>
      widget.dark ? AppColors.lockTextMuted : AppColors.childTextMuted;

  void _submit() {
    final draft = ExtraTimeRequestDraft(minutes: _minutes, reason: _reason);
    final onSubmitted = widget.onSubmitted;
    if (onSubmitted != null) {
      onSubmitted(draft);
    } else {
      // FR-11 (Hợp): không truyền onSubmitted thì gửi thẳng lên Firestore qua
      // ChildRequestSender đăng ký ở app.dart (test không có thì bỏ qua).
      final messenger = ScaffoldMessenger.maybeOf(context);
      context
          .read<ChildRequestSender?>()
          ?.sendExtraTime(minutes: draft.minutes, reason: draft.reason)
          .catchError((Object e) {
            debugPrint('Gửi yêu cầu thêm giờ thất bại: $e');
            if (mounted) setState(() => _sent = false);
            messenger?.showSnackBar(
              const SnackBar(
                content: Text('Chưa gửi được. Kiểm tra mạng rồi thử lại nhé.'),
              ),
            );
          });
    }
    setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    return _sent ? _buildWaiting() : _buildCompose();
  }

  Widget _buildCompose() {
    const options = ExtraTimeRequestForm.minuteOptions;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Xin bố mẹ thêm giờ',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _fg,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _OptionChip(
                  label: '${options[i]} phút',
                  selected: options[i] == _minutes,
                  dark: widget.dark,
                  height: 48,
                  onTap: () => setState(() => _minutes = options[i]),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in ExtraTimeRequestForm.reasonOptions)
              _OptionChip(
                label: r,
                selected: r == _reason,
                dark: widget.dark,
                height: 44,
                onTap: () => setState(() => _reason = r),
              ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.childText,
            textStyle: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: const Text('Gửi cho bố mẹ'),
        ),
      ],
    );
  }

  Widget _buildWaiting() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Đã gửi! Đang chờ bố mẹ…',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: _fg,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Thêm $_minutes phút · "$_reason"',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: _muted),
          ),
        ],
      ),
    );
  }
}

/// Nút chọn dạng viên thuốc, có trạng thái chọn cho trình đọc màn hình.
class _OptionChip extends StatelessWidget {
  const _OptionChip({
    required this.label,
    required this.selected,
    required this.dark,
    required this.height,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool dark;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, border) = dark
        ? (
            selected ? AppColors.surface : Colors.transparent,
            selected ? AppColors.lockBackground : AppColors.surface,
            selected ? AppColors.surface : AppColors.lockOutline,
          )
        : (
            selected ? AppColors.accent : AppColors.surface,
            AppColors.childText,
            selected ? AppColors.accent : AppColors.accentBorder,
          );
    final radius = BorderRadius.circular(14);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
