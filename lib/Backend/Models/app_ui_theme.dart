enum AppUiTheme {
  femaleLight, // Nữ - Sáng: hồng trắng
  femaleDark,  // Nữ - Tối: đen hồng
  maleLight,   // Nam - Sáng: xanh trắng
  maleDark,    // Nam - Tối: đen xanh
}

extension AppUiThemeX on AppUiTheme {
  bool get isFemale => this == AppUiTheme.femaleLight || this == AppUiTheme.femaleDark;
  bool get isMale => this == AppUiTheme.maleLight || this == AppUiTheme.maleDark;
  bool get isDark => this == AppUiTheme.femaleDark || this == AppUiTheme.maleDark;
  bool get isLight => !isDark;

  // Chuyển sang chế độ sáng tương ứng giữ nguyên giới tính
  AppUiTheme get toLight => isFemale ? AppUiTheme.femaleLight : AppUiTheme.maleLight;
  // Chuyển sang chế độ tối tương ứng giữ nguyên giới tính
  AppUiTheme get toDark => isFemale ? AppUiTheme.femaleDark : AppUiTheme.maleDark;

  // Toggle sáng/tối
  AppUiTheme get toggleBrightness => isDark ? toLight : toDark;
}
