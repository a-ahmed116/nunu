import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';
import 'palette.dart';

abstract final class AppTheme {
  static ThemeData dark() => _build(Brightness.dark, AppColors.night);
  static ThemeData light() => _build(Brightness.light, AppColors.day);

  static ThemeData _build(Brightness brightness, Palette palette) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      secondary: palette.secondary,
      onSecondary: palette.onSecondary,
      error: AppColors.broken,
      onError: AppColors.white,
      surface: palette.sky,
      onSurface: palette.ink,
    );
    return ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.sky,
      canvasColor: palette.sky,
      fontFamily: AppTextStyles.family,
      textTheme: TextTheme(
        headlineMedium: AppTextStyles.heading(palette.ink, 26),
        bodyMedium: AppTextStyles.copy(palette.ink, 16, weight: 400),
      ),
      useMaterial3: true,
      splashFactory: NoSplash.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.sky,
        foregroundColor: palette.ink,
        elevation: 0,
        systemOverlayStyle: brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
      ),
    );
  }
}
