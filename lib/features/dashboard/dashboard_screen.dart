import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/models/child_profile.dart';
import 'children_provider.dart';

/// Dashboard phụ huynh (FR-06, người phụ trách: Trân).
/// Bản mẫu: danh sách con + nút Tạm dừng (FR-10) để minh họa luồng
/// Repository → Provider → UI cho cả nhóm.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ChildrenProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Các con')),
      body: _buildBody(state),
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
      padding: const EdgeInsets.all(16),
      itemCount: state.children.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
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
    final subtitle = child.isPaired
        ? '${child.deviceName} · Pin ${child.batteryLevel ?? '?'}%'
        : 'Chưa liên kết máy';
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Text(_initial(child.name))),
        title: Text(child.name),
        subtitle: Text(subtitle),
        trailing: child.isPaired
            ? Switch(
                value: child.paused,
                onChanged: (_) =>
                    context.read<ChildrenProvider>().togglePause(child),
              )
            : null,
      ),
    );
  }
}
