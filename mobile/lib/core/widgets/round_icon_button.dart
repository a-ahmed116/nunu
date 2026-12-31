import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'nunu_icons.dart';
import 'nunu_tap.dart';

enum RoundIconStyle { pill, panel, control, controlOn }

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.glyph,
    required this.semanticLabel,
    required this.onPressed,
    this.size = 48,
    this.iconSize = 24,
    this.style = RoundIconStyle.pill,
    this.enabled = true,
    this.sortKey,
  });

  final NunuGlyph glyph;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final double size;
  final double iconSize;
  final RoundIconStyle style;
  final bool enabled;
  final SemanticsSortKey? sortKey;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final (fill, icon, border) = switch (style) {
      RoundIconStyle.pill => (palette.pill, palette.ink, null),
      RoundIconStyle.panel => (AppColors.panel, AppColors.cream, null),
      RoundIconStyle.control => (
        AppColors.control,
        AppColors.cream,
        AppColors.control,
      ),
      RoundIconStyle.controlOn => (
        AppColors.control,
        AppColors.amber,
        AppColors.amber,
      ),
    };
    final hit = math.max(size, AppSpacing.minTouch);
    return NunuTap(
      label: semanticLabel,
      onPressed: onPressed,
      enabled: enabled,
      sortKey: sortKey,
      child: SizedBox(
        width: hit,
        height: hit,
        child: Center(
          child: Opacity(
            opacity: enabled ? 1 : 0.4,
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: fill,
                shape: BoxShape.circle,
                border: border == null
                    ? null
                    : Border.all(color: border, width: 2.5),
              ),
              child: NunuIcon(glyph, size: iconSize, color: icon),
            ),
          ),
        ),
      ),
    );
  }
}
