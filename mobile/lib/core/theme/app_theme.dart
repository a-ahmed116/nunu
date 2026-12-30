import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

abstract final class AppTheme {
  static ThemeData dark() => _build(Brightness.dark);
  static ThemeData light() => _build(Brightness.light);

  static ThemeData _build(Brightness brightness) {
    final ground = AppColors.ground(brightness);
    final ink = AppColors.ink(brightness);
    final scheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.selected(brightness),
      onPrimary: AppColors.onSelected(brightness),
      secondary: AppColors.mint(brightness),
      onSecondary: AppColors.onSelected(brightness),
      error: AppColors.red(brightness),
      onError: AppColors.white,
      surface: ground,
      onSurface: ink,
    );
    return ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: ground,
      canvasColor: ground,
      fontFamily: AppTextStyles.family,
      textTheme: AppTextStyles.textTheme(brightness),
      useMaterial3: true,
      splashFactory: NoSplash.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: ground,
        foregroundColor: ink,
        elevation: 0,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
    );
  }
}
