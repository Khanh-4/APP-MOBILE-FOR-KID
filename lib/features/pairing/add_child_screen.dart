import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/child_repository.dart';
import '../auth/auth_state_provider.dart';
import 'add_child_provider.dart';
import 'child_avatars.dart';

/// Thêm hồ sơ con (màn 5 trong docs/06-screens.md, FR-03; người phụ trách:
/// Hợp). Lưu xong thì chuyển thẳng sang màn hiện mã QR để liên kết máy.
class AddChildScreen extends StatefulWidget {
  const AddChildScreen({super.key});

  /// Dựng màn kèm Provider riêng; dùng trong bảng route của `app.dart`.
  static Widget route(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AddChildProvider(
        repository: context.read<ChildRepository>(),
        parentUid: context.read<AuthStateProvider>().user!.uid,
      ),
      child: const AddChildScreen(),
    );
  }

  @override
  State<AddChildScreen> createState() => _AddChildScreenState();
}

class _AddChildScreenState extends State<AddChildScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  int? _birthYear;
  String? _avatar;

  /// Trẻ từ 2 tới 17 tuổi.
  static List<int> _years() {
    final now = DateTime.now().year;
    return [for (var y = now - 2; y >= now - 17; y--) y];
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final child = await context.read<AddChildProvider>().add(
      name: _name.text,
      birthYear: _birthYear!,
      avatar: _avatar,
    );
    if (child == null || !mounted) return;
    Navigator.pushReplacementNamed(
      context,
      AppRoutes.pairChild,
      arguments: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AddChildProvider>();
    final error = state.errorMessage;
    return Scaffold(
      appBar: AppBar(title: const Text('Thêm con')),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              const Text(
                'Sau bước này, app sẽ hiện mã QR. '
                'Dùng máy của con quét mã để liên kết.',
                style: TextStyle(fontSize: 15, color: AppColors.textMuted),
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _name,
                enabled: !state.isSaving,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Tên gọi của con',
                  hintText: 'Ví dụ: Bé An',
                  prefixIcon: Icon(Icons.child_care),
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Nhập tên của con' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<int>(
                initialValue: _birthYear,
                decoration: const InputDecoration(
                  labelText: 'Năm sinh',
                  prefixIcon: Icon(Icons.cake_outlined),
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final y in _years())
                    DropdownMenuItem(value: y, child: Text('$y')),
                ],
                onChanged: state.isSaving
                    ? null
                    : (y) => setState(() => _birthYear = y),
                validator: (y) => y == null ? 'Chọn năm sinh' : null,
              ),
              const SizedBox(height: 20),
              const Text(
                'Chọn avatar (không bắt buộc)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 10),
              AvatarPicker(
                selected: _avatar,
                onChanged: (key) => setState(() => _avatar = key),
              ),
              if (error != null) ...[
                const SizedBox(height: 16),
                Text(error, style: const TextStyle(color: AppColors.danger)),
              ],
              const SizedBox(height: 28),
              FilledButton(
                onPressed: state.isSaving ? null : _save,
                child: state.isSaving
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Tiếp tục'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
