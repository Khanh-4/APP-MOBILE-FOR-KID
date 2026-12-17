import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/local/device_store.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/pairing_repository.dart';
import 'child_pairing_provider.dart';
import 'pairing_scan_screen.dart';

/// Hồ sơ con mà máy này đã liên kết. [ChildPairingGate] cung cấp qua
/// Provider cho mọi màn phía con: `context.read<PairedChild>().childId`.
@immutable
class PairedChild {
  const PairedChild(this.childId);

  final String childId;
}

/// Cửa vào máy con (FR-03; người phụ trách: Hợp): máy chưa liên kết thì
/// hiện màn quét QR; đã liên kết thì hiện [builder] (trang của con, Khánh).
class ChildPairingGate extends StatefulWidget {
  const ChildPairingGate({
    super.key,
    required this.builder,
    this.scanner,
    this.deviceName = readDeviceName,
  });

  final WidgetBuilder builder;

  /// Thay khung camera trong test.
  final Widget? scanner;

  /// Lấy tên máy ghi lên hồ sơ con; test truyền hàm giả vì không có plugin.
  final Future<String> Function() deviceName;

  /// Tên máy, ví dụ "samsung SM-A155F"; ngoài Android thì "Thiết bị".
  static Future<String> readDeviceName() async {
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final info = await DeviceInfoPlugin().androidInfo.timeout(
          const Duration(seconds: 3),
        );
        return '${info.manufacturer} ${info.model}'.trim();
      }
    } catch (e) {
      debugPrint('Không đọc được tên máy: $e');
    }
    return 'Thiết bị';
  }

  @override
  State<ChildPairingGate> createState() => _ChildPairingGateState();
}

class _ChildPairingGateState extends State<ChildPairingGate> {
  bool _loading = true;
  String? _childId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final childId = await context.read<DeviceStore>().pairedChildId();
    if (!mounted) return;
    setState(() {
      _childId = childId;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final childId = _childId;
    if (childId == null) {
      return ChangeNotifierProvider(
        create: (context) => ChildPairingProvider(
          auth: context.read<AuthRepository>(),
          pairing: context.read<PairingRepository>(),
          store: context.read<DeviceStore>(),
          deviceName: widget.deviceName,
          onPaired: (id) {
            if (mounted) setState(() => _childId = id);
          },
        ),
        child: PairingScanScreen(scanner: widget.scanner),
      );
    }
    return Provider<PairedChild>.value(
      value: PairedChild(childId),
      child: Builder(builder: widget.builder),
    );
  }
}
