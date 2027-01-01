import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'requests_provider.dart';
import 'requests_screen.dart';

/// Nút chuông trên dashboard phụ huynh (FR-11; người phụ trách: Hợp): hiện
/// số yêu cầu đang chờ, bấm thì mở [RequestsScreen]. Khi con vừa gửi yêu cầu
/// mới thì hiện thông báo ngay trên màn hình đang mở.
///
/// Không có [RequestsProvider] phía trên (ví dụ test riêng dashboard) thì
/// nút không hiện gì.
class RequestsButton extends StatefulWidget {
  const RequestsButton({super.key});

  /// Mở danh sách yêu cầu, dùng chung [provider] với dashboard.
  static Future<void> open(BuildContext context, RequestsProvider provider) {
    return Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider.value(
          value: provider,
          child: const RequestsScreen(),
        ),
      ),
    );
  }

  @override
  State<RequestsButton> createState() => _RequestsButtonState();
}

class _RequestsButtonState extends State<RequestsButton> {
  RequestsProvider? _provider;
  StreamSubscription<PendingRequest>? _arrivals;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<RequestsProvider?>();
    if (identical(provider, _provider)) return;
    _arrivals?.cancel();
    _provider = provider;
    _arrivals = provider?.arrivals.listen(_announce);
  }

  void _announce(PendingRequest item) {
    final provider = _provider;
    if (!mounted || provider == null) return;
    // Chỉ báo khi dashboard đang ở trên cùng; đang mở danh sách yêu cầu thì
    // yêu cầu mới đã hiện ngay trong danh sách.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(RequestsScreen.describe(item)),
          duration: const Duration(seconds: 6),
          // SnackBar có nút bấm mặc định không tự ẩn.
          persist: false,
          action: SnackBarAction(
            label: 'Xem',
            onPressed: () => RequestsButton.open(context, provider),
          ),
        ),
      );
  }

  @override
  void dispose() {
    _arrivals?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RequestsProvider?>();
    if (provider == null) return const SizedBox.shrink();
    final count = provider.count;
    return IconButton(
      tooltip: 'Yêu cầu của con',
      onPressed: () => RequestsButton.open(context, provider),
      icon: Badge(
        isLabelVisible: count > 0,
        label: Text('$count'),
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}
