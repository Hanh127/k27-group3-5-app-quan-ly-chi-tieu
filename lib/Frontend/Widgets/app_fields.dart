import 'package:flutter/material.dart';

import 'package:expense_manager_app/Frontend/theme/app_theme.dart';

class AppTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final AppPalette palette;
  final TextInputType? keyboardType;
  final bool obscureText;
  final VoidCallback? onToggleObscure;

  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    required this.icon,
    required this.palette,
    this.keyboardType,
    this.obscureText = false,
    this.onToggleObscure,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      style: TextStyle(color: palette.textColor),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: palette.primary),
        suffixIcon: onToggleObscure == null
            ? null
            : IconButton(
                onPressed: onToggleObscure,
                icon: Icon(
                  obscureText ? Icons.visibility_off : Icons.visibility,
                ),
              ),
      ),
    );
  }
}
