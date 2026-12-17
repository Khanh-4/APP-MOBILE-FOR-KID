import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/child_request.dart';
import '../pairing/child_avatars.dart';
import 'requests_provider.dart';

/// Danh sách yêu cầu đang chờ của các con (FR-11, FR-12; người phụ trách:
/// Hợp). Đồng ý xin thêm giờ thì số phút được cộng ngay vào hôm nay của con;
/// đồng ý app mới thì app đó được mở khóa.
///
/// Dùng chung [RequestsProvider] với nút chuông trên dashboard
/// ([RequestsButton]), nên danh sách cập nhật realtime.
class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key, this.now});

  /// Giờ hiện tại để hiển thị "5 phút trước"; để trống thì dùng giờ máy.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RequestsProvider>();
    final items = state.pending;
    final error = state.errorMessage;
    return Scaffold(
      appBar: AppBar(title: const Text('Yêu cầu của con')),
      body: SafeArea(
        child: state.isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  if (error != null) ...[
                    _ErrorBanner(
                      message: error,
                      onClose: context.read<RequestsProvider>().clearError,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (items.isEmpty)
                    const _Empty()
                  else
                    for (final item in items) ...[
                      _RequestCard(
                        item: item,
                        busy: state.isBusy(item.request.id),
                        now: now ?? DateTime.now(),
                      ),
                      const SizedBox(height: 14),
                    ],
                ],
              ),
      ),
    );
  }

  /// "Vừa xong", "5 phút trước", "2 giờ trước", hoặc ngày giờ cụ thể.
  static String timeAgo(DateTime? at, DateTime now) {
    if (at == null) return 'Vừa xong';
    final diff = now.difference(at);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(at.day)}/${two(at.month)} ${two(at.hour)}:${two(at.minute)}';
  }

  /// Câu tóm tắt một yêu cầu, dùng cả ở thông báo trên dashboard.
  static String describe(PendingRequest item) {
    final r = item.request;
    return switch (r.type) {
      RequestType.extraTime => '${item.child.name} xin thêm ${r.minutes} phút',
      RequestType.newApp => '${item.child.name} muốn dùng ${r.appLabel}',
    };
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.item,
    required this.busy,
    required this.now,
  });

  final PendingRequest item;
  final bool busy;
  final DateTime now;

  Future<void> _act(BuildContext context, {required bool approve}) async {
    final provider = context.read<RequestsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final request = item.request;
    final ok = approve
        ? await provider.approve(request)
        : await provider.deny(request);
    if (!ok) return;
    final name = item.child.name;
    final text = switch ((approve, request.type)) {
      (true, RequestType.extraTime) =>
        'Đã cho $name thêm ${request.minutes} phút hôm nay.',
      (true, RequestType.newApp) => 'Đã cho $name dùng ${request.appLabel}.',
      (false, _) => 'Đã từ chối yêu cầu của $name.',
    };
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final request = item.request;
    final isTime = request.type == RequestType.extraTime;
    final detail = isTime
        ? (request.reason.isEmpty ? null : 'Lý do: ${request.reason}')
        : (request.appName != null ? request.packageName : null);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ChildAvatar(child: item.child, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      RequestsScreen.describe(item),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      RequestsScreen.timeAgo(request.createdAt, now),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                isTime ? Icons.more_time : Icons.apps,
                color: AppColors.primary,
              ),
            ],
          ),
          if (detail != null) ...[
            const SizedBox(height: 10),
            Text(detail, style: const TextStyle(color: AppColors.textMuted)),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: busy ? null : () => _act(context, approve: false),
                  child: const Text('Từ chối'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: busy ? null : () => _act(context, approve: true),
                  child: busy
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Text('Đồng ý'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(top: 80),
      child: Column(
        children: [
          Icon(
            Icons.mark_email_read_outlined,
            size: 64,
            color: AppColors.textMuted,
          ),
          SizedBox(height: 14),
          Text(
            'Không có yêu cầu nào đang chờ.',
            style: TextStyle(fontSize: 16, color: AppColors.textMuted),
          ),
          SizedBox(height: 4),
          Text(
            'Khi con xin thêm giờ, yêu cầu sẽ hiện ở đây ngay.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.dangerDeep),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.dangerDeep),
            ),
          ),
          IconButton(
            tooltip: 'Đóng',
            onPressed: onClose,
            icon: const Icon(Icons.close, color: AppColors.dangerDeep),
          ),
        ],
      ),
    );
  }
}
