import 'package:flutter/material.dart';

abstract final class AppTextStyles {
  static const String family = 'ReadexPro';
  static const String headingFamily = 'BalooBhaijaan2';

  static TextStyle heading(Color color, double size, {double? height}) =>
      _style(
        family: headingFamily,
        color: color,
        size: size,
        weight: 700,
        height: height,
      );

  static TextStyle copy(
    Color color,
    double size, {
    double weight = 500,
    double? height,
    bool tabular = false,
  }) => _style(
    family: family,
    color: color,
    size: size,
    weight: weight,
    height: height,
    tabular: tabular,
  );

  static TextStyle _style({
    required String family,
    required Color color,
    required double size,
    required double weight,
    double? height,
    bool tabular = false,
  }) {
    return TextStyle(
      fontFamily: family,
      fontFamilyFallback: const [AppTextStyles.family],
      fontSize: size,
      fontWeight: FontWeight.values.firstWhere(
        (value) => value.value == weight.round(),
      ),
      fontVariations: [FontVariation('wght', weight)],
      color: color,
      height: height,
      leadingDistribution: TextLeadingDistribution.even,
      letterSpacing: 0,
      fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
    );
  }
}
