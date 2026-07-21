import 'package:flutter/material.dart';

import 'package:expense_manager_app/Frontend/theme/app_theme.dart';

class LoadingPage extends StatelessWidget {
  final AppPalette palette;

  const LoadingPage({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: palette.background,
      body: Center(
        child: CircularProgressIndicator(color: palette.primary),
      ),
    );
  }
}
