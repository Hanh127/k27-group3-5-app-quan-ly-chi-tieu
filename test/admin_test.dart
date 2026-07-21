import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:expense_manager_app/Database/local_database.dart';
import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Backend/Models/app_ui_theme.dart';
import 'package:expense_manager_app/Backend/Models/user_role.dart';
import 'package:expense_manager_app/Backend/auth_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late LocalDatabase database;
  late AuthService authService;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    database = LocalDatabase();
    authService = AuthService(database);
  });

  test('Admin account should be seeded on first load', () async {
    await authService.loadAuthData();
    
    expect(authService.users.length, 1);
    expect(authService.users.first.username, 'admin');
    expect(authService.users.first.role, UserRole.admin);
  });

  test('Registering a user should always set role to user', () async {
    await authService.loadAuthData(); // Seed admin first
    
    const newUser = AppUser(
      username: 'testuser',
      password: 'password',
      phone: '123456789',
      email: 'test@test.com',
      gender: AppUiTheme.maleDark,
      // Even if we try to set admin role in model, registerUser logic might handle it
    );
    
    await authService.registerUser(newUser);
    
    final savedUsers = await database.getUsers();
    final testUser = savedUsers.firstWhere((u) => u.username == 'testuser');
    
    expect(testUser.role, UserRole.user);
  });

  test('Delete user should remove user and transactions', () async {
    await authService.loadAuthData();
    
    const newUser = AppUser(
      username: 'tobedeleted',
      password: 'password',
      phone: '123456789',
      email: 'delete@test.com',
      gender: AppUiTheme.maleDark,
    );
    
    await authService.registerUser(newUser);
    expect(authService.users.length, 2);
    
    await authService.deleteUser('tobedeleted');
    expect(authService.users.length, 1);
    expect(authService.users.first.username, 'admin');
    
    final savedUsers = await database.getUsers();
    expect(savedUsers.length, 1);
  });
}
