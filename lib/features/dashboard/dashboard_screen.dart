import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/child_profile.dart';
import '../auth/auth_state_provider.dart';
import 'children_provider.dart';

/// Dashboard phụ huynh (FR-06, người phụ trách: Trân).
/// Bản mẫu: danh sách con + nút Tạm dừng (FR-10) để minh họa luồng
/// Repository → Provider → UI cho cả nhóm. Giao diện theo canvas
/// "Trang chủ phụ huynh"; thanh thời gian đã dùng sẽ thêm khi có dữ liệu.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ChildrenProvider>();
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        titleSpacing: 20,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Xin chào',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
            Text(
              'Các con của bạn',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          // FR-01 (Hợp): đăng xuất; ParentGate tự quay về màn đăng nhập.
          IconButton(
            tooltip: 'Đăng xuất',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthStateProvider>().signOut(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _buildBody(state),
      // FR-03 (Hợp): thêm hồ sơ con rồi liên kết máy bằng QR.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, AppRoutes.addChild),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Thêm con'),
      ),
    );
  }

  Widget _buildBody(ChildrenProvider state) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = state.errorMessage;
    if (error != null && state.children.isEmpty) {
      return Center(child: Text(error));
    }
    if (state.children.isEmpty) {
      return const Center(child: Text('Chưa có con nào. Thêm con để bắt đầu.'));
    }
    return ListView.separated(
      // Chừa chỗ cho nút "Thêm con" nổi ở góc dưới.
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
      itemCount: state.children.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) => _ChildCard(child: state.children[i]),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.child});

  final ChildProfile child;

  /// Chữ cái đầu của tên gọi (từ cuối trong tên tiếng Việt): "Bé An" → "A".
  static String _initial(String name) {
    final words = name.trim().split(RegExp(r'\s+'));
    final given = words.last;
    return given.isEmpty ? '?' : given.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final paired = child.isPaired;
    final subtitle = paired
        ? '${child.deviceName} · Pin ${child.batteryLevel ?? '?'}%'
        : 'Chưa liên kết máy';
    return AppCard(
      // Hợp (FR-03, FR-07): chưa liên kết thì hiện mã QR, rồi thì đặt luật.
      onTap: () => Navigator.pushNamed(
        context,
        paired ? AppRoutes.childRules : AppRoutes.pairChild,
        arguments: child,
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: paired ? AppColors.primarySoft : AppColors.accentSoft,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              _initial(child.name),
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: paired ? AppColors.primary : AppColors.accentDeep,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  child.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (paired)
            Switch(
              value: child.paused,
              onChanged: (_) =>
                  context.read<ChildrenProvider>().togglePause(child),
            ),
        ],
      ),
    );
  }
}
