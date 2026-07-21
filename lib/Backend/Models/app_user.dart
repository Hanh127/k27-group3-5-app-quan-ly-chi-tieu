import 'app_ui_theme.dart';
import 'user_role.dart';

class AppUser {
  final String username;
  final String password;
  final String phone;
  final String email;
  final AppUiTheme gender;
  final UserRole role;

  const AppUser({
    required this.username,
    required this.password,
    required this.phone,
    required this.email,
    required this.gender,
    this.role = UserRole.user,
  });

  AppUser copyWith({
    String? username,
    String? password,
    String? phone,
    String? email,
    AppUiTheme? gender,
    UserRole? role,
  }) {
    return AppUser(
      username: username ?? this.username,
      password: password ?? this.password,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      gender: gender ?? this.gender,
      role: role ?? this.role,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'username': username,
      'password': password,
      'phone': phone,
      'email': email,
      'gender': gender.name,
      'role': role.name,
    };
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      username: json['username'],
      password: json['password'],
      phone: json['phone'],
      email: json['email'],
      gender: AppUiTheme.values.byName(json['gender']),
      role: json['role'] != null 
          ? UserRole.values.byName(json['role']) 
          : UserRole.user,
    );
  }
}
