import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/child_repository.dart';
import 'data/repositories/fake_child_repository.dart';
import 'features/auth/role_selection_screen.dart';
import 'features/child/child_home_screen.dart';
import 'features/dashboard/children_provider.dart';
import 'features/dashboard/dashboard_screen.dart';

/// Gốc của app: nơi DUY NHẤT khởi tạo repository và Provider dùng chung.
/// Khi nối Firebase chỉ cần truyền repository thật vào đây.
class KidTimeApp extends StatelessWidget {
  const KidTimeApp({super.key, required this.childRepository});

  final ChildRepository childRepository;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ChildRepository>.value(value: childRepository),
        ChangeNotifierProvider(
          create: (_) => ChildrenProvider(
            repository: childRepository,
            // Tạm dùng phụ huynh mẫu cho tới khi có đăng nhập (FR-01).
            parentUid: FakeChildRepository.demoParentUid,
          ),
        ),
      ],
      child: MaterialApp(
        title: 'KidTime',
        debugShowCheckedModeBanner: false,
        // Bản mẫu chỉ có giao diện sáng; màn hình máy con tự bọc AppTheme.child().
        theme: AppTheme.parent(),
        initialRoute: AppRoutes.roleSelection,
        routes: {
          AppRoutes.roleSelection: (_) => const RoleSelectionScreen(),
          AppRoutes.parentHome: (_) => const DashboardScreen(),
          AppRoutes.childHome: (_) => const ChildHomeScreen(),
        },
      ),
    );
  }
}
