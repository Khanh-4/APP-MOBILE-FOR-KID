import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/child_repository.dart';
import '../dashboard/children_provider.dart';
import '../dashboard/dashboard_screen.dart';
import 'auth_state_provider.dart';
import 'login_screen.dart';

/// Cửa vào phía phụ huynh (route `/parent`, FR-01; người phụ trách: Hợp).
///
/// Chưa đăng nhập thì hiện [LoginScreen]; đã đăng nhập thì hiện dashboard với
/// danh sách con của đúng tài khoản đó. Đăng xuất thì tự quay về đăng nhập.
class ParentGate extends StatelessWidget {
  const ParentGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStateProvider>();
    if (auth.isInitializing) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final user = auth.user;
    // Phiên ẩn danh là của máy con (FR-03), không phải tài khoản phụ huynh.
    if (user == null || user.isAnonymous) return const LoginScreen();

    return ChangeNotifierProvider(
      // Đổi tài khoản thì tạo Provider mới, không giữ danh sách con cũ.
      key: ValueKey(user.uid),
      create: (context) => ChildrenProvider(
        repository: context.read<ChildRepository>(),
        parentUid: user.uid,
      ),
      child: const DashboardScreen(),
    );
  }
}
