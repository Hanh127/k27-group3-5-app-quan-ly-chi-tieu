import 'package:expense_manager_app/Database/local_database.dart';
import 'package:expense_manager_app/Backend/api_service.dart';
import 'package:expense_manager_app/Backend/Models/app_ui_theme.dart';
import 'package:expense_manager_app/Backend/Models/app_user.dart';
import 'package:expense_manager_app/Backend/Models/user_role.dart';

class AuthService {
  final LocalDatabase database;
  final ApiService apiService = ApiService();

  AuthService(this.database);

  List<AppUser> users = [];
  AppUser? currentUser;
  AppUiTheme previewTheme = AppUiTheme.femaleLight;

  Future<void> loadAuthData() async {
    // 1. Lưu cấu hình admin mặc định lên máy chủ (để đồng bộ)
    const defaultAdmin = AppUser(
      username: 'admin',
      password: 'admin123',
      phone: '0000000000',
      email: 'admin@app.com',
      gender: AppUiTheme.maleDark,
      role: UserRole.admin,
    );
    await apiService.saveUserOnServer(defaultAdmin);
    await database.saveUser(defaultAdmin);

    // 2. Kiểm tra phiên đăng nhập đã lưu
    final savedUsername = await database.getCurrentUsername();

    if (savedUsername != null && savedUsername.isNotEmpty) {
      // Thử lấy thông tin từ server để đồng bộ mới nhất
      final serverUser = await apiService.getUser(savedUsername);
      if (serverUser != null) {
        currentUser = serverUser;
        previewTheme = serverUser.gender;
        await database.saveUser(serverUser);
      } else {
        // Fallback offline
        final localUsers = await database.getUsers();
        for (final user in localUsers) {
          if (user.username == savedUsername) {
            currentUser = user;
            previewTheme = user.gender;
            break;
          }
        }
      }
    }

    // 3. Đồng bộ danh sách người dùng cho admin
    users = await database.getUsers();
  }

  Future<String?> loginUser(String username, String password) async {
    final cleanUsername = username.trim();
    final cleanPassword = password.trim();

    if (cleanUsername.isEmpty || cleanPassword.isEmpty) {
      return 'Vui lòng nhập tài khoản và mật khẩu';
    }

    // 1. Thử gọi API xác thực từ MySQL
    final serverUser = await apiService.getUser(cleanUsername);
    if (serverUser != null) {
      if (serverUser.password == cleanPassword) {
        await database.saveUser(serverUser);
        await database.saveCurrentUsername(serverUser.username);
        currentUser = serverUser;
        previewTheme = serverUser.gender;
        return null;
      } else {
        return 'Sai tài khoản hoặc mật khẩu';
      }
    }

    // 2. Fallback offline nếu không kết nối được server
    AppUser? foundUser;
    final localUsers = await database.getUsers();
    for (final user in localUsers) {
      if (user.username.toLowerCase() == cleanUsername.toLowerCase() && 
          user.password == cleanPassword) {
        foundUser = user;
        break;
      }
    }

    if (foundUser == null) {
      return 'Sai tài khoản hoặc mật khẩu';
    }

    await database.saveCurrentUsername(foundUser.username);
    currentUser = foundUser;
    previewTheme = foundUser.gender;
    return null;
  }

  Future<String?> registerUser(AppUser newUser) async {
    // 1. Kiểm tra tài khoản trên MySQL
    final existingUser = await apiService.getUser(newUser.username);
    if (existingUser != null) return 'Tài khoản đã tồn tại';

    final userToSave = newUser.copyWith(role: UserRole.user);

    // 2. Đẩy lên server MySQL
    final success = await apiService.saveUserOnServer(userToSave);
    if (!success) {
      return 'Không thể kết nối đến máy chủ MySQL để đăng ký';
    }

    // 3. Lưu offline và lưu phiên
    await database.saveUser(userToSave);
    await database.saveCurrentUsername(userToSave.username);

    currentUser = userToSave;
    previewTheme = userToSave.gender;
    
    // Nạp lại danh sách local
    users = await database.getUsers();
    return null;
  }

  Future<String?> resetPassword(String identifier, String newPassword) async {
    final cleanIdentifier = identifier.trim().toLowerCase();
    final cleanPassword = newPassword.trim();

    if (cleanIdentifier.isEmpty || cleanPassword.isEmpty) {
      return 'Vui lòng nhập tài khoản/email/số điện thoại và mật khẩu mới';
    }
    if (cleanPassword.length < 4) {
      return 'Mật khẩu mới phải từ 4 ký tự trở lên';
    }

    // Lấy danh sách local để tìm
    users = await database.getUsers();
    final index = users.indexWhere((user) {
      return user.username.toLowerCase() == cleanIdentifier ||
          user.email.toLowerCase() == cleanIdentifier ||
          user.phone.toLowerCase() == cleanIdentifier;
    });

    if (index == -1) return 'Không tìm thấy tài khoản';

    final updatedUser = users[index].copyWith(password: cleanPassword);
    
    // Đồng bộ lên MySQL
    await apiService.saveUserOnServer(updatedUser);
    
    // Lưu local
    users[index] = updatedUser;
    await database.saveUser(updatedUser);

    if (currentUser?.username == updatedUser.username) {
      currentUser = updatedUser;
    }

    return null;
  }

  Future<void> logout() async {
    await database.clearCurrentUsername();
    currentUser = null;
    previewTheme = AppUiTheme.femaleLight;
  }

  Future<void> changeGenderTheme(AppUiTheme value) async {
    if (currentUser == null) {
      previewTheme = value;
      return;
    }

    final updatedUser = currentUser!.copyWith(gender: value);

    // Đồng bộ MySQL
    await apiService.saveUserOnServer(updatedUser);
    
    // Lưu local
    await database.saveUser(updatedUser);

    currentUser = updatedUser;
    previewTheme = value;
  }

  Future<String?> updateUser(AppUser updatedUser) async {
    // Đồng bộ MySQL
    await apiService.saveUserOnServer(updatedUser);

    // Lưu local
    await database.saveUser(updatedUser);

    if (currentUser?.username == updatedUser.username) {
      currentUser = updatedUser;
    }

    return null;
  }

  Future<void> deleteUser(String username) async {
    // Xóa trên MySQL
    await apiService.deleteUserOnServer(username);
    
    // Xóa local
    await database.deleteUser(username);
    
    users.removeWhere((u) => u.username == username);
  }

  Future<void> getAllUserData() async {
    // Tải danh sách người dùng
    // Admin có thể gọi GET /users từ API
    try {
      final res = await apiService.get('/users');
      if (res is List) {
        final List<AppUser> loadedUsers = res.map((u) => AppUser.fromJson(u)).toList();
        users = loadedUsers;
        // Cập nhật local cache
        await database.saveUsers(loadedUsers);
        return;
      }
    } catch (_) {}

    // Fallback offline
    users = await database.getUsers();
  }
}
