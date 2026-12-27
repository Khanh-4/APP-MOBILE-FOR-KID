import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import 'child_home_screen.dart';
import 'child_sync.dart';
import 'child_today_provider.dart';
import 'permission_setup_provider.dart';
import 'permission_setup_screen.dart';

/// Cửa vào máy con (route `/child`; người phụ trách: Khánh).
///
/// Kiểm tra quyền mỗi lần mở và mỗi lần app quay lại từ nền (FR-04): thiếu
/// quyền thì hiện [PermissionSetupScreen], đủ thì hiện [ChildHomeScreen].
class ChildGate extends StatefulWidget {
  const ChildGate({super.key});

  @override
  State<ChildGate> createState() => _ChildGateState();
}

class _ChildGateState extends State<ChildGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<PermissionSetupProvider>().refresh(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Quay về từ Cài đặt (vừa bật quyền) hoặc từ app khác (có thể vừa tắt quyền).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<PermissionSetupProvider>().refresh();
      // Vừa dùng app khác: số phút đã đổi, đọc lại ngay thay vì chờ 30 giây.
      context.read<ChildTodayProvider?>()?.refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PermissionSetupProvider>();
    if (provider.status == null) {
      return Theme(
        data: AppTheme.child(),
        child: Scaffold(
          body: Center(
            child: provider.errorMessage == null
                ? const CircularProgressIndicator()
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      provider.errorMessage!,
                      textAlign: TextAlign.center,
                    ),
                  ),
          ),
        ),
      );
    }
    // Đủ quyền bắt buộc là bật giám sát và nhận luật ngay (FR-04, FR-09), kể cả
    // khi còn hiện màn cấp quyền: nếu chờ bấm "Tiếp tục" thì con chỉ cần không
    // bấm là máy không bị giới hạn. null trong test không dựng ChildSync.
    final sync = context.read<ChildSync?>();
    if (provider.requiredGranted && sync != null && !sync.isStarted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => sync.start());
    }
    if (provider.showSetup) {
      return Theme(
        data: AppTheme.child(),
        child: const PermissionSetupScreen(),
      );
    }
    return const ChildHomeScreen();
  }
}
