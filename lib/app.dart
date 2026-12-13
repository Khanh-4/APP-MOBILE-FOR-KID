import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/child_repository.dart';
import 'data/repositories/fake_child_repository.dart';
import 'features/auth/role_selection_screen.dart';
import 'features/child/child_gate.dart';
import 'features/child/permission_setup_provider.dart';
import 'features/child/usage_provider.dart';
import 'features/child/usage_spike_screen.dart';
import 'features/dashboard/children_provider.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'native/native_bridge.dart';

/// Gốc của app: nơi DUY NHẤT khởi tạo repository và Provider dùng chung.
/// Khi nối Firebase chỉ cần truyền repository thật vào đây.
class KidTimeApp extends StatelessWidget {
  const KidTimeApp({
    super.key,
    required this.childRepository,
    required this.nativeBridge,
  });

  final ChildRepository childRepository;

  /// Cầu nối Kotlin; `main.dart` chọn bản thật (Android) hoặc bản giả.
  final NativeBridge nativeBridge;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ChildRepository>.value(value: childRepository),
        Provider<NativeBridge>.value(value: nativeBridge),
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
          // Máy con: kiểm tra quyền trước khi vào trang chính (FR-04).
          AppRoutes.childHome: (context) => ChangeNotifierProvider(
            create: (_) =>
                PermissionSetupProvider(bridge: context.read<NativeBridge>()),
            child: const ChildGate(),
          ),
          // Provider sống theo màn hình: đóng màn thì dispose luôn.
          AppRoutes.usageSpike: (context) => ChangeNotifierProvider(
            create: (_) => UsageProvider(bridge: context.read<NativeBridge>()),
            child: const UsageSpikeScreen(),
          ),
        },
      ),
    );
  }
}
