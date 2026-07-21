import 'package:flutter/material.dart';

import 'package:expense_manager_app/Backend/Models/app_ui_theme.dart';

class AppPalette {
  final String name;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color primary;
  final Color secondary;
  final Color background;
  final Color surface;
  final Color textColor;
  final Color mutedTextColor;
  final Color incomeColor;
  final Color expenseColor;
  final Brightness brightness;

  const AppPalette({
    required this.name,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.primary,
    required this.secondary,
    required this.background,
    required this.surface,
    required this.textColor,
    required this.mutedTextColor,
    required this.incomeColor,
    required this.expenseColor,
    required this.brightness,
  });
}

class AppPalettes {
  // Nữ - Sáng: hồng trắng
  static const femaleLight = AppPalette(
    name: 'Sáng',
    title: 'Giao diện sáng',
    subtitle: 'Hồng nhẹ nhàng',
    icon: Icons.wb_sunny,
    primary: Color(0xFFE91E63),
    secondary: Color(0xFF8E24AA),
    background: Color(0xFFFFF1F8),
    surface: Color(0xFFFFFFFF),
    textColor: Color(0xFF32122F),
    mutedTextColor: Color(0xFF7A5872),
    incomeColor: Color(0xFF00A86B),
    expenseColor: Color(0xFFE91E63),
    brightness: Brightness.light,
  );

  // Nữ - Tối: đen hồng
  static const femaleDark = AppPalette(
    name: 'Tối',
    title: 'Giao diện tối',
    subtitle: 'Hồng đêm huyền bí',
    icon: Icons.nights_stay,
    primary: Color(0xFFFF4D8C),
    secondary: Color(0xFFAA2E6B),
    background: Color(0xFF1A0A12),
    surface: Color(0xFF2A1020),
    textColor: Color(0xFFFFE4F0),
    mutedTextColor: Color(0xFFBB8AAA),
    incomeColor: Color(0xFF25D366),
    expenseColor: Color(0xFFFF4D8C),
    brightness: Brightness.dark,
  );

  // Nam - Sáng: xanh trắng
  static const maleLight = AppPalette(
    name: 'Sáng',
    title: 'Giao diện sáng',
    subtitle: 'Xanh tươi mạnh mẽ',
    icon: Icons.wb_sunny,
    primary: Color(0xFF0072E5),
    secondary: Color(0xFF0D47A1),
    background: Color(0xFFF0F6FF),
    surface: Color(0xFFFFFFFF),
    textColor: Color(0xFF0A1A2E),
    mutedTextColor: Color(0xFF5A7899),
    incomeColor: Color(0xFF00A86B),
    expenseColor: Color(0xFFE53935),
    brightness: Brightness.light,
  );

  // Nam - Tối: đen xanh
  static const maleDark = AppPalette(
    name: 'Tối',
    title: 'Giao diện tối',
    subtitle: 'Xanh đen mạnh mẽ',
    icon: Icons.nights_stay,
    primary: Color(0xFF00A3FF),
    secondary: Color(0xFF0D47A1),
    background: Color(0xFF07111F),
    surface: Color(0xFF101B2D),
    textColor: Color(0xFFEAF4FF),
    mutedTextColor: Color(0xFFA8BCD4),
    incomeColor: Color(0xFF25D366),
    expenseColor: Color(0xFFFF5E6C),
    brightness: Brightness.dark,
  );

  // Tương thích ngược (dùng mặc định)
  static const female = femaleLight;
  static const male = maleDark;
}

AppPalette paletteFromTheme(AppUiTheme theme) {
  switch (theme) {
    case AppUiTheme.femaleLight:
      return AppPalettes.femaleLight;
    case AppUiTheme.femaleDark:
      return AppPalettes.femaleDark;
    case AppUiTheme.maleLight:
      return AppPalettes.maleLight;
    case AppUiTheme.maleDark:
      return AppPalettes.maleDark;
  }
}

ThemeData buildThemeData(AppPalette palette) {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: palette.primary,
    brightness: palette.brightness,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: palette.brightness,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: palette.background,
    appBarTheme: AppBarTheme(
      centerTitle: true,
      backgroundColor: palette.background,
      foregroundColor: palette.textColor,
      elevation: 0,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: palette.primary,
      foregroundColor: Colors.white,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.primary,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      labelStyle: TextStyle(color: palette.mutedTextColor),
      hintStyle: TextStyle(color: palette.mutedTextColor.withValues(alpha: 0.75)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: palette.primary.withValues(alpha: 0.35)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: palette.primary, width: 2),
      ),
    ),
  );
}
