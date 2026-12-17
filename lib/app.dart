import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes.dart';
import 'core/theme/app_theme.dart';
import 'data/local/device_store.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/child_repository.dart';
import 'data/repositories/pairing_repository.dart';
import 'data/repositories/rules_repository.dart';
import 'features/auth/auth_state_provider.dart';
import 'features/auth/parent_gate.dart';
import 'features/auth/role_selection_screen.dart';
import 'features/child/child_gate.dart';
import 'features/child/permission_setup_provider.dart';
import 'features/child/usage_provider.dart';
import 'features/child/usage_spike_screen.dart';
import 'features/pairing/add_child_screen.dart';
import 'features/pairing/child_pairing_gate.dart';
import 'features/pairing/pairing_qr_screen.dart';
import 'features/rules/rules_screen.dart';
import 'native/native_bridge.dart';

/// Gốc của app: nơi DUY NHẤT khởi tạo repository và Provider dùng chung.
/// `main.dart` chọn bản thật (Firebase) hay bản giả của từng repository.
class KidTimeApp extends StatelessWidget {
  const KidTimeApp({
    super.key,
    required this.authRepository,
    required this.childRepository,
    required this.pairingRepository,
    required this.rulesRepository,
    required this.deviceStore,
    required this.nativeBridge,
  });

  final AuthRepository authRepository;
  final ChildRepository childRepository;
  final PairingRepository pairingRepository;
  final RulesRepository rulesRepository;
  final DeviceStore deviceStore;

  /// Cầu nối Kotlin; `main.dart` chọn bản thật (Android) hoặc bản giả.
  final NativeBridge nativeBridge;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: authRepository),
        Provider<ChildRepository>.value(value: childRepository),
        Provider<PairingRepository>.value(value: pairingRepository),
        Provider<RulesRepository>.value(value: rulesRepository),
        Provider<DeviceStore>.value(value: deviceStore),
        Provider<NativeBridge>.value(value: nativeBridge),
        // Phiên đăng nhập sống suốt app; ChildrenProvider tạo trong ParentGate
        // theo uid của phụ huynh đang đăng nhập.
        ChangeNotifierProvider(
          create: (_) => AuthStateProvider(repository: authRepository),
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
          // Chưa đăng nhập thì hiện màn đăng nhập, rồi mới tới dashboard (FR-01).
          AppRoutes.parentHome: (_) => const ParentGate(),
          // FR-03, FR-07, FR-08 (Hợp): thêm con, liên kết QR, đặt luật.
          AppRoutes.addChild: AddChildScreen.route,
          AppRoutes.pairChild: PairingQrScreen.route,
          AppRoutes.childRules: RulesScreen.route,
          // Máy con: chưa liên kết thì quét QR (FR-03), rồi kiểm tra quyền
          // trước khi vào trang chính (FR-04).
          AppRoutes.childHome: (_) => ChildPairingGate(
            builder: (context) => ChangeNotifierProvider(
              create: (_) =>
                  PermissionSetupProvider(bridge: context.read<NativeBridge>()),
              child: const ChildGate(),
            ),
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
