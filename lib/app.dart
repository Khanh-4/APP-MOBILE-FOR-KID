import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/routes.dart';
import 'core/theme/app_theme.dart';
import 'data/local/device_store.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/child_device_repository.dart';
import 'data/repositories/child_repository.dart';
import 'data/repositories/pairing_repository.dart';
import 'data/repositories/request_repository.dart';
import 'data/repositories/rules_repository.dart';
import 'features/auth/auth_state_provider.dart';
import 'features/auth/parent_gate.dart';
import 'features/auth/role_selection_screen.dart';
import 'features/child/child_gate.dart';
import 'features/child/child_sync.dart';
import 'features/child/child_today_provider.dart';
import 'features/child/permission_setup_provider.dart';
import 'features/child/usage_provider.dart';
import 'features/child/usage_spike_screen.dart';
import 'features/pairing/add_child_screen.dart';
import 'features/pairing/child_pairing_gate.dart';
import 'features/pairing/pairing_qr_screen.dart';
import 'features/requests/child_request_sender.dart';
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
    required this.requestRepository,
    required this.childDeviceRepository,
    required this.deviceStore,
    required this.nativeBridge,
    this.initialRole,
  });

  final AuthRepository authRepository;
  final ChildRepository childRepository;
  final PairingRepository pairingRepository;
  final RulesRepository rulesRepository;
  final RequestRepository requestRepository;

  /// Luật cho máy con đã liên kết (Khánh).
  final ChildDeviceRepository childDeviceRepository;
  final DeviceStore deviceStore;

  /// Vai trò đã lưu trên máy (FR-02): mở thẳng màn của vai trò đó, không có
  /// màn chọn vai trò phía sau. `null` = hỏi vai trò.
  final DeviceRole? initialRole;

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
        Provider<RequestRepository>.value(value: requestRepository),
        Provider<ChildDeviceRepository>.value(value: childDeviceRepository),
        Provider<DeviceStore>.value(value: deviceStore),
        Provider<NativeBridge>.value(value: nativeBridge),
        // FR-11: máy con gửi yêu cầu từ trang chính lẫn màn khóa.
        Provider(
          create: (_) => ChildRequestSender(
            requests: requestRepository,
            deviceStore: deviceStore,
          ),
        ),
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
        initialRoute: _initialRoute,
        // Chỉ mở đúng một màn đầu tiên (mặc định Flutter còn đặt màn `/` phía
        // dưới), để Back trên máy con không quay về chọn vai trò.
        onGenerateInitialRoutes: (name) => [
          MaterialPageRoute<void>(
            settings: RouteSettings(name: name),
            builder: _routes[name] ?? _routes[AppRoutes.roleSelection]!,
          ),
        ],
        routes: _routes,
      ),
    );
  }

  String get _initialRoute => switch (initialRole) {
    DeviceRole.parent => AppRoutes.parentHome,
    DeviceRole.child => AppRoutes.childHome,
    null => AppRoutes.roleSelection,
  };

  static final Map<String, WidgetBuilder> _routes = {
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
      builder: (context) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                PermissionSetupProvider(bridge: context.read<NativeBridge>()),
          ),
          // FR-04, FR-09: bật giám sát với childId thật, nhận luật từ
          // Firestore. ChildGate gọi start() khi đã đủ quyền.
          ChangeNotifierProvider(
            create: (_) => ChildSync(
              childId: context.read<PairedChild>().childId,
              repository: context.read<ChildDeviceRepository>(),
              bridge: context.read<NativeBridge>(),
            ),
          ),
          // FR-05: trang chính hiện tên con, số phút còn lại theo luật thật.
          ChangeNotifierProvider(
            create: (context) => ChildTodayProvider(
              childId: context.read<PairedChild>().childId,
              repository: context.read<ChildDeviceRepository>(),
              sync: context.read<ChildSync>(),
              bridge: context.read<NativeBridge>(),
            ),
          ),
        ],
        child: const ChildGate(),
      ),
    ),
    // Provider sống theo màn hình: đóng màn thì dispose luôn.
    AppRoutes.usageSpike: (context) => ChangeNotifierProvider(
      create: (_) => UsageProvider(bridge: context.read<NativeBridge>()),
      child: const UsageSpikeScreen(),
    ),
  };
}
