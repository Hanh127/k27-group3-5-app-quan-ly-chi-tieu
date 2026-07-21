import 'package:flutter/material.dart';

import 'package:expense_manager_app/Database/local_database.dart';
import 'package:expense_manager_app/Backend/Models/app_ui_theme.dart';
import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Backend/Models/user_role.dart';
import 'package:expense_manager_app/Backend/auth_service.dart';
import 'package:expense_manager_app/Backend/transaction_service.dart';
import 'package:expense_manager_app/Frontend/theme/app_theme.dart';
import 'package:expense_manager_app/Frontend/Pages/admin_page.dart';
import 'package:expense_manager_app/Frontend/Pages/auth_page.dart';
import 'package:expense_manager_app/Frontend/Pages/home_page.dart';
import 'package:expense_manager_app/Frontend/Pages/loading_page.dart';

class ExpenseApp extends StatefulWidget {
  const ExpenseApp({super.key});

  @override
  State<ExpenseApp> createState() => _ExpenseAppState();
}

class _ExpenseAppState extends State<ExpenseApp> {
  late final LocalDatabase database;
  late final AuthService authService;
  late final TransactionService transactionService;

  bool isLoading = true;

  AppPalette get palette {
    try {
      return paletteFromTheme(
        authService.currentUser?.gender ?? authService.previewTheme,
      );
    } catch (e) {
      // Fallback palette nếu có lỗi
      return AppPalettes.femaleLight;
    }
  }

  @override
  void initState() {
    super.initState();
    database = LocalDatabase();
    authService = AuthService(database);
    transactionService = TransactionService(database);
    loadAuthData();
  }

  Future<void> loadAuthData() async {
    try {
      await authService.loadAuthData();
    } catch (e) {
      debugPrint('Error loading auth data: $e');
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<String?> loginUser(String username, String password) async {
    final error = await authService.loginUser(username, password);
    if (!mounted) return error;
    setState(() {});
    return error;
  }

  Future<String?> registerUser(AppUser user) async {
    final error = await authService.registerUser(user);
    if (!mounted) return error;
    setState(() {});
    return error;
  }

  Future<String?> resetPassword(String identifier, String newPassword) async {
    final error = await authService.resetPassword(identifier, newPassword);
    if (!mounted) return error;
    setState(() {});
    return error;
  }

  Future<void> logout() async {
    await authService.logout();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> changeGenderTheme(AppUiTheme value) async {
    await authService.changeGenderTheme(value);
    if (!mounted) return;
    setState(() {});
  }

  Future<String?> updateUser(AppUser updatedUser) async {
    final error = await authService.updateUser(updatedUser);
    if (!mounted) return error;
    setState(() {});
    return error;
  }

  @override
  Widget build(BuildContext context) {
    final currentPalette = palette;

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Quản lý chi tiêu',
      theme: buildThemeData(currentPalette),
      home: isLoading
          ? LoadingPage(palette: currentPalette)
          : authService.currentUser == null
              ? AuthPage(
                  palette: currentPalette,
                  selectedGender: authService.previewTheme,
                  onGenderChanged: changeGenderTheme,
                  onLogin: loginUser,
                  onRegister: registerUser,
                  onResetPassword: resetPassword,
                )
              : authService.currentUser!.role == UserRole.admin
                  ? AdminPage(
                      currentUser: authService.currentUser!,
                      authService: authService,
                      transactionService: transactionService,
                      onLogout: logout,
                    )
                  : HomePage(
                      currentUser: authService.currentUser!,
                      transactionService: transactionService,
                      onGenderChanged: changeGenderTheme,
                      onUpdateUser: updateUser,
                      onLogout: logout,
                    ),
    );
  }
}
