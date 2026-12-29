import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import 'parent_notifications.dart';

class ParentNotificationsScreen extends StatefulWidget {
  const ParentNotificationsScreen({super.key, required this.inbox});

  final ParentNotifications inbox;

  @override
  State<ParentNotificationsScreen> createState() =>
      _ParentNotificationsScreenState();
}

class _ParentNotificationsScreenState extends State<ParentNotificationsScreen> {
  bool _unreadOnly = false;

  @override
  Widget build(BuildContext context) {
    final inbox = widget.inbox;
    return ListenableBuilder(
      listenable: inbox,
      builder: (context, _) {
        final notices = inbox.notices
            .where((notice) => !_unreadOnly || !notice.isRead)
            .toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Thông báo'),
            actions: [
              IconButton(
                tooltip: 'Đánh dấu tất cả đã đọc',
                onPressed: inbox.unreadCount == 0 ? null : inbox.markAllRead,
                icon: const Icon(Icons.done_all),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Tất cả'),
                      selected: !_unreadOnly,
                      onSelected: (_) => setState(() => _unreadOnly = false),
                    ),
                    ChoiceChip(
                      label: Text('Chưa đọc (${inbox.unreadCount})'),
                      selected: _unreadOnly,
                      onSelected: (_) => setState(() => _unreadOnly = true),
                    ),
                  ],
                ),
              ),
              if (inbox.isDemo)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    'Thông báo mẫu',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              if (inbox.syncError case final message?)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(message),
                ),
              Expanded(
                child: notices.isEmpty
                    ? Center(
                        child: Text(
                          _unreadOnly
                              ? 'Không có thông báo chưa đọc'
                              : 'Chưa có thông báo',
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                        itemCount: notices.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final notice = notices[index];
                          return _NoticeCard(
                            key: ValueKey(notice.id),
                            notice: notice,
                            onRead: () => inbox.markRead(notice.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({super.key, required this.notice, required this.onRead});

  final ParentNotice notice;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final (title, icon, color, background) = switch (notice.type) {
      ParentNoticeType.nearLimit => (
        'Sắp hết giờ',
        Icons.timer_outlined,
        AppColors.accentDeep,
        AppColors.accentSoft,
      ),
      ParentNoticeType.request => (
        'Yêu cầu mới',
        Icons.more_time,
        AppColors.primary,
        AppColors.primarySoft,
      ),
      ParentNoticeType.sos => (
        'SOS ưu tiên cao',
        Icons.warning_amber_rounded,
        AppColors.dangerDeep,
        AppColors.dangerSoft,
      ),
      ParentNoticeType.zoneEntered => (
        'Vào vùng an toàn',
        Icons.login,
        AppColors.success,
        AppColors.successSoft,
      ),
      ParentNoticeType.zoneExited => (
        'Rời vùng an toàn',
        Icons.logout,
        AppColors.accentDeep,
        AppColors.accentSoft,
      ),
      ParentNoticeType.offline => (
        'Máy con mất kết nối',
        Icons.wifi_off,
        AppColors.textMuted,
        AppColors.track,
      ),
      ParentNoticeType.permissionLost => (
        'Máy con đã tắt quyền',
        Icons.gpp_bad_outlined,
        AppColors.dangerDeep,
        AppColors.dangerSoft,
      ),
      ParentNoticeType.permissionRestored => (
        'Máy con đã bật lại quyền',
        Icons.verified_user_outlined,
        AppColors.success,
        AppColors.successSoft,
      ),
    };
    final at = notice.createdAt.toLocal();
    final hh = at.hour.toString().padLeft(2, '0');
    final mm = at.minute.toString().padLeft(2, '0');
    return Semantics(
      label: notice.isRead ? 'Đã đọc' : 'Chưa đọc',
      child: AppCard(
        color: notice.type == ParentNoticeType.sos
            ? AppColors.dangerSoft
            : AppColors.surface,
        onTap: notice.isRead ? null : onRead,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Icon(icon, size: 22, color: color),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.titleMedium?.copyWith(color: color)),
                  const SizedBox(height: 3),
                  Text(notice.message),
                  const SizedBox(height: 5),
                  Text(
                    '$hh:$mm · ${at.day}/${at.month}',
                    style: theme.bodySmall,
                  ),
                ],
              ),
            ),
            if (!notice.isRead) ...[
              const SizedBox(width: 8),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Icon(Icons.circle, size: 9, color: AppColors.primary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
