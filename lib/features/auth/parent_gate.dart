import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/child_repository.dart';
import '../../data/repositories/request_repository.dart';
import '../dashboard/children_provider.dart';
import '../dashboard/dashboard_screen.dart';
import '../requests/requests_provider.dart';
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

    return MultiProvider(
      // Đổi tài khoản thì tạo Provider mới, không giữ dữ liệu của tài khoản cũ.
      key: ValueKey(user.uid),
      providers: [
        ChangeNotifierProvider(
          create: (context) => ChildrenProvider(
            repository: context.read<ChildRepository>(),
            parentUid: user.uid,
          ),
        ),
        // FR-11, FR-12: yêu cầu của các con, sống cùng dashboard để nút
        // chuông đếm và báo yêu cầu mới realtime.
        ChangeNotifierProvider(
          create: (context) => RequestsProvider(
            children: context.read<ChildRepository>(),
            requests: context.read<RequestRepository>(),
            parentUid: user.uid,
          ),
        ),
      ],
      child: const DashboardScreen(),
    );
  }
}
