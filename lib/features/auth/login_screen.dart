import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import 'auth_state_provider.dart';
import 'auth_validators.dart';
import 'role_selection_screen.dart';

/// Đăng nhập / đăng ký / quên mật khẩu của phụ huynh (FR-01, người phụ
/// trách: Hợp).
///
/// Màn này không tự chuyển trang: đăng nhập thành công thì [ParentGate] thấy
/// có người dùng và tự hiện dashboard.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _isRegister = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _toggleMode() {
    setState(() => _isRegister = !_isRegister);
    _formKey.currentState?.reset();
    context.read<AuthStateProvider>().clearError();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthStateProvider>();
    if (_isRegister) {
      await auth.register(
        displayName: _name.text,
        email: _email.text,
        password: _password.text,
      );
    } else {
      await auth.signIn(email: _email.text, password: _password.text);
    }
  }

  Future<void> _forgotPassword() async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ResetPasswordDialog(initialEmail: _email.text.trim()),
    );
    if (email == null || !mounted) return;

    final auth = context.read<AuthStateProvider>();
    final sent = await auth.sendPasswordReset(email);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Đã gửi email đặt lại mật khẩu tới $email. Kiểm tra cả mục Spam.'
              : auth.errorMessage ?? 'Không gửi được email.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStateProvider>();
    final busy = auth.isSubmitting;
    final error = auth.errorMessage;

    return Scaffold(
      appBar: AppBar(
        actions: [
          // FR-02: máy này không phải của phụ huynh thì chọn lại vai trò.
          TextButton(
            onPressed: busy
                ? null
                : () => RoleSelectionScreen.changeRole(context),
            child: const Text('Đổi vai trò'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            children: [
              Text(
                _isRegister ? 'Tạo tài khoản phụ huynh' : 'Đăng nhập',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _isRegister
                    ? 'Dùng tài khoản này để quản lý máy của các con.'
                    : 'Chào mừng bạn quay lại KidTime.',
                style: const TextStyle(
                  fontSize: 15,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 28),
              if (_isRegister) ...[
                TextFormField(
                  controller: _name,
                  enabled: !busy,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  decoration: _decoration('Tên của bạn', Icons.person_outline),
                  validator: AuthValidators.displayName,
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _email,
                enabled: !busy,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                decoration: _decoration('Email', Icons.mail_outline),
                validator: AuthValidators.email,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                enabled: !busy,
                obscureText: _obscurePassword,
                textInputAction: _isRegister
                    ? TextInputAction.next
                    : TextInputAction.done,
                autofillHints: [
                  _isRegister
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                onFieldSubmitted: _isRegister ? null : (_) => _submit(),
                decoration: _decoration('Mật khẩu', Icons.lock_outline)
                    .copyWith(
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Hiện mật khẩu'
                            : 'Ẩn mật khẩu',
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                      ),
                    ),
                validator: AuthValidators.password,
              ),
              if (_isRegister) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _confirm,
                  enabled: !busy,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: _decoration(
                    'Nhập lại mật khẩu',
                    Icons.lock_outline,
                  ),
                  validator: (value) =>
                      AuthValidators.confirmPassword(value, _password.text),
                ),
              ],
              if (!_isRegister)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: busy ? null : _forgotPassword,
                    child: const Text('Quên mật khẩu?'),
                  ),
                )
              else
                const SizedBox(height: 20),
              if (error != null) ...[
                _ErrorBanner(message: error),
                const SizedBox(height: 14),
              ],
              FilledButton(
                onPressed: busy ? null : _submit,
                child: busy
                    ? const SizedBox.square(
                        dimension: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Text(_isRegister ? 'Đăng ký' : 'Đăng nhập'),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'hoặc',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        context.read<AuthStateProvider>().signInWithGoogle();
                      },
                icon: const Text(
                  'G',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                label: const Text('Tiếp tục với Google'),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _isRegister ? 'Đã có tài khoản?' : 'Chưa có tài khoản?',
                    style: const TextStyle(color: AppColors.textMuted),
                  ),
                  TextButton(
                    onPressed: busy ? null : _toggleMode,
                    child: Text(_isRegister ? 'Đăng nhập' : 'Đăng ký'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static InputDecoration _decoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: AppColors.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.border),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.dangerDeep),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.dangerDeep),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hỏi email cần đặt lại mật khẩu; trả về email đó, hoặc `null` nếu hủy.
class _ResetPasswordDialog extends StatefulWidget {
  const _ResetPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_ResetPasswordDialog> createState() => _ResetPasswordDialogState();
}

class _ResetPasswordDialogState extends State<_ResetPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  void _send() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _email.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đặt lại mật khẩu'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập email đã đăng ký, KidTime sẽ gửi đường dẫn '
              'để bạn đặt mật khẩu mới.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              autofocus: true,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Email'),
              validator: AuthValidators.email,
              onFieldSubmitted: (_) => _send(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
          onPressed: _send,
          child: const Text('Gửi'),
        ),
      ],
    );
  }
}
