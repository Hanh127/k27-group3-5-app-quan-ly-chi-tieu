import 'package:flutter/material.dart';

import 'package:expense_manager_app/Backend/Models/app_ui_theme.dart';
import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Frontend/theme/app_theme.dart';
import 'package:expense_manager_app/Frontend/Widgets/app_fields.dart';

class AuthPage extends StatefulWidget {
  final AppPalette palette;
  final AppUiTheme selectedGender;
  final ValueChanged<AppUiTheme> onGenderChanged;
  final Future<String?> Function(String username, String password) onLogin;
  final Future<String?> Function(AppUser user) onRegister;
  final Future<String?> Function(String identifier, String newPassword)
      onResetPassword;

  const AuthPage({
    super.key,
    required this.palette,
    required this.selectedGender,
    required this.onGenderChanged,
    required this.onLogin,
    required this.onRegister,
    required this.onResetPassword,
  });

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  int mode = 0;
  bool isLoading = false;
  bool hideLoginPassword = true;
  bool hideRegisterPassword = true;
  bool hideNewPassword = true;

  final loginUsernameController = TextEditingController();
  final loginPasswordController = TextEditingController();

  final registerUsernameController = TextEditingController();
  final registerPasswordController = TextEditingController();
  final registerPhoneController = TextEditingController();
  final registerEmailController = TextEditingController();

  final forgotIdentifierController = TextEditingController();
  final forgotNewPasswordController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Prefill default admin credentials for quick testing
    loginUsernameController.text = 'admin';
    loginPasswordController.text = 'admin123';
  }

  @override
  void dispose() {
    loginUsernameController.dispose();
    loginPasswordController.dispose();
    registerUsernameController.dispose();
    registerPasswordController.dispose();
    registerPhoneController.dispose();
    registerEmailController.dispose();
    forgotIdentifierController.dispose();
    forgotNewPasswordController.dispose();
    super.dispose();
  }

  void showMessage(String message, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.green : null,
      ),
    );
  }

  Future<void> runAction(
    Future<String?> Function() action,
    String successText,
  ) async {
    if (isLoading) return;
    setState(() => isLoading = true);
    final error = await action();
    if (!mounted) return;
    setState(() => isLoading = false);

    if (error != null) {
      showMessage(error);
    } else {
      showMessage(successText, success: true);
    }
  }

  Future<void> handleLogin() async {
    await runAction(
      () => widget.onLogin(
        loginUsernameController.text,
        loginPasswordController.text,
      ),
      'Đăng nhập thành công',
    );
  }

  Future<void> handleRegister() async {
    final username = registerUsernameController.text.trim();
    final password = registerPasswordController.text.trim();
    final phone = registerPhoneController.text.trim();
    final email = registerEmailController.text.trim();

    if (username.length < 3) {
      showMessage('Tài khoản phải từ 3 ký tự trở lên');
      return;
    }
    if (password.length < 4) {
      showMessage('Mật khẩu phải từ 4 ký tự trở lên');
      return;
    }
    if (phone.length < 9) {
      showMessage('Số điện thoại chưa hợp lệ');
      return;
    }
    if (!email.contains('@') || !email.contains('.')) {
      showMessage('Email chưa hợp lệ');
      return;
    }

    final newUser = AppUser(
      username: username,
      password: password,
      phone: phone,
      email: email,
      gender: widget.selectedGender,
    );

    await runAction(() => widget.onRegister(newUser), 'Đăng ký thành công');
  }

  Future<void> handleForgotPassword() async {
    await runAction(
      () => widget.onResetPassword(
        forgotIdentifierController.text,
        forgotNewPasswordController.text,
      ),
      'Đổi mật khẩu thành công. Hãy đăng nhập lại.',
    );

    if (!mounted) return;
    setState(() => mode = 0);
  }

  Widget buildGenderSelector() {
    final palette = widget.palette;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.primary.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                widget.selectedGender.isFemale ? Icons.female : Icons.male,
                color: palette.primary,
              ),
              const SizedBox(width: 8),
              Text(
                'Chọn giới tính',
                style: TextStyle(
                  color: palette.textColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              Text(
                widget.selectedGender.isFemale ? 'Nữ' : 'Nam',
                style: TextStyle(color: palette.mutedTextColor),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<AppUiTheme>(
            selected: {widget.selectedGender},
            segments: const [
              ButtonSegment(
                value: AppUiTheme.femaleLight,
                label: Text('Nữ'),
                icon: Icon(Icons.female),
              ),
              ButtonSegment(
                value: AppUiTheme.maleLight,
                label: Text('Nam'),
                icon: Icon(Icons.male),
              ),
            ],
            onSelectionChanged: (value) => widget.onGenderChanged(value.first),
          ),
        ],
      ),
    );
  }

  Widget buildModeSelector() {
    if (mode == 2) {
      return const SizedBox.shrink();
    }
    return SegmentedButton<int>(
      selected: {mode},
      segments: const [
        ButtonSegment(value: 0, label: Text('Đăng nhập'), icon: Icon(Icons.login)),
        ButtonSegment(
          value: 1,
          label: Text('Đăng ký'),
          icon: Icon(Icons.person_add_alt_1),
        ),
      ],
      onSelectionChanged: (value) {
        setState(() => mode = value.first);
      },
    );
  }

  Widget buildLoginForm() {
    final palette = widget.palette;

    return Column(
      children: [
        AppTextField(
          controller: loginUsernameController,
          label: 'Tài khoản',
          icon: Icons.person_outline,
          palette: palette,
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: loginPasswordController,
          label: 'Mật khẩu',
          icon: Icons.lock_outline,
          palette: palette,
          obscureText: hideLoginPassword,
          onToggleObscure: () {
            setState(() => hideLoginPassword = !hideLoginPassword);
          },
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: isLoading ? null : handleLogin,
            icon: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.login),
            label: const Text('Đăng nhập'),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => mode = 2),
          child: Text('Quên mật khẩu?', style: TextStyle(color: palette.primary)),
        ),
      ],
    );
  }

  Widget buildRegisterForm() {
    final palette = widget.palette;

    return Column(
      children: [
        buildGenderSelector(),
        const SizedBox(height: 12),
        AppTextField(
          controller: registerUsernameController,
          label: 'Tài khoản đăng ký',
          icon: Icons.account_circle_outlined,
          palette: palette,
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: registerPasswordController,
          label: 'Mật khẩu',
          icon: Icons.lock_outline,
          palette: palette,
          obscureText: hideRegisterPassword,
          onToggleObscure: () {
            setState(() => hideRegisterPassword = !hideRegisterPassword);
          },
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: registerPhoneController,
          label: 'Số điện thoại',
          icon: Icons.phone_android,
          palette: palette,
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: registerEmailController,
          label: 'Email',
          icon: Icons.email_outlined,
          palette: palette,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: isLoading ? null : handleRegister,
            icon: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.person_add_alt_1),
            label: const Text('Đăng ký tài khoản'),
          ),
        ),
      ],
    );
  }

  Widget buildForgotForm() {
    final palette = widget.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Nhập tài khoản, email hoặc số điện thoại đã đăng ký để đổi mật khẩu.',
          style: TextStyle(color: palette.mutedTextColor),
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: forgotIdentifierController,
          label: 'Tài khoản / Email / Số điện thoại',
          icon: Icons.search,
          palette: palette,
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: forgotNewPasswordController,
          label: 'Mật khẩu mới',
          icon: Icons.lock_reset,
          palette: palette,
          obscureText: hideNewPassword,
          onToggleObscure: () {
            setState(() => hideNewPassword = !hideNewPassword);
          },
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: isLoading ? null : handleForgotPassword,
            icon: const Icon(Icons.save),
            label: const Text('Đổi mật khẩu'),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => mode = 0),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Quay lại đăng nhập'),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: LinearGradient(
                    colors: [palette.primary, palette.secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: palette.primary.withValues(alpha: 0.25),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.account_balance_wallet, color: Colors.white, size: 42),
                    SizedBox(height: 14),
                    Text(
                      'Quản lý chi tiêu',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Đăng nhập để quản lý thu chi cá nhân',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 0,
                color: palette.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      buildModeSelector(),
                      const SizedBox(height: 18),
                      Text(
                        mode == 0
                            ? 'Đăng nhập tài khoản'
                            : mode == 1
                                ? 'Tạo tài khoản mới'
                                : 'Quên mật khẩu',
                        style: TextStyle(
                          color: palette.textColor,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (mode == 0) buildLoginForm(),
                      if (mode == 1) buildRegisterForm(),
                      if (mode == 2) buildForgotForm(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
