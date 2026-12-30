import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTextStyles {
  static const String family = 'ReadexPro';

  static TextStyle _base({
    required double size,
    required double weight,
    required Color color,
    double? height,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: FontWeight.values.firstWhere(
        (value) => value.value == weight.round(),
        orElse: () => FontWeight.w400,
      ),
      fontVariations: [FontVariation('wght', weight)],
      color: color,
      height: height,
      letterSpacing: 0,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }

  static TextStyle display(Color color) =>
      _base(size: 30, weight: 700, color: color, height: 44 / 30);
  static TextStyle title(Color color) =>
      _base(size: 28, weight: 700, color: color, height: 40 / 28);
  static TextStyle headline(Color color) =>
      _base(size: 22, weight: 700, color: color, height: 34 / 22);
  static TextStyle status(Color color) =>
      _base(size: 20, weight: 600, color: color);
  static TextStyle button(Color color) =>
      _base(size: 20, weight: 700, color: color);
  static TextStyle sheetButton(Color color) =>
      _base(size: 18, weight: 600, color: color);
  static TextStyle bodyLarge(Color color) =>
      _base(size: 18, weight: 400, color: color, height: 28 / 18);
  static TextStyle bodyStrong(Color color) =>
      _base(size: 18, weight: 600, color: color, height: 28 / 18);
  static TextStyle body(Color color) =>
      _base(size: 17, weight: 400, color: color, height: 26 / 17);
  static TextStyle secondaryButton(Color color) =>
      _base(size: 17, weight: 500, color: color);
  static TextStyle secondary(Color color) =>
      _base(size: 16, weight: 400, color: color, height: 26 / 16);
  static TextStyle label(Color color) =>
      _base(size: 15, weight: 500, color: color, height: 22 / 15);
  static TextStyle labelRegular(Color color) =>
      _base(size: 15, weight: 400, color: color, height: 22 / 15);
  static TextStyle labelStrong(Color color) =>
      _base(size: 15, weight: 600, color: color);
  static TextStyle pill(Color color) =>
      _base(size: 15, weight: 700, color: color);
  static TextStyle rowLine(Color color) =>
      _base(size: 15, weight: 400, color: color, height: 23 / 15);
  static TextStyle dimTitle(Color color) =>
      _base(size: 26, weight: 600, color: color, height: 38 / 26);
  static TextStyle statement(Color color) =>
      _base(size: 28, weight: 700, color: color, height: 42 / 28);
  static TextStyle caption(Color color) =>
      _base(size: 14, weight: 400, color: color);
  static TextStyle timer(Color color) =>
      _base(size: 16, weight: 400, color: color, tabular: true);
  static TextStyle eventTime(Color color) =>
      _base(size: 17, weight: 400, color: color, tabular: true);
  static TextStyle axis(Color color) => _base(
        size: 14,
        weight: 400,
        color: color,
        height: 20 / 14,
        tabular: true,
      );
  static TextStyle wordmark(Color color) =>
      _base(size: 22, weight: 700, color: color, height: 40 / 22);

  static TextTheme textTheme(Brightness brightness) {
    final ink = AppColors.ink(brightness);
    return TextTheme(
      displayLarge: display(ink),
      headlineMedium: title(ink),
      titleLarge: headline(ink),
      titleMedium: status(ink),
      bodyLarge: bodyLarge(ink),
      bodyMedium: body(ink),
      bodySmall: secondary(AppColors.secondary(brightness)),
      labelLarge: button(ink),
      labelMedium: label(ink),
      labelSmall: caption(ink),
    );
  }
}
