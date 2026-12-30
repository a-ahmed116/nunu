import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'nunu_icons.dart';

enum RoundIconStyle { outline, card, glass, filled, close, camera }

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.glyph,
    required this.semanticLabel,
    required this.onPressed,
    this.size = 48,
    this.iconSize,
    this.style = RoundIconStyle.outline,
    this.enabled = true,
  });

  final NunuGlyph glyph;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final double size;
  final double? iconSize;
  final RoundIconStyle style;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ink = AppColors.ink(brightness);
    final look = _look(brightness, ink);
    final drawnIcon = iconSize ?? (size >= 60 ? 28 : (size <= 44 ? 20 : 22));
    final hit = math.max(size, AppSpacing.minTouch);
    final tap = enabled ? onPressed : null;
    return Semantics(
      button: true,
      enabled: tap != null,
      label: semanticLabel,
      onTap: tap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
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
                  color: look.fill,
                  shape: BoxShape.circle,
                  border: look.border == null
                      ? null
                      : Border.all(color: look.border!, width: look.borderWidth),
                ),
                child: NunuIcon(glyph, size: drawnIcon, color: look.icon),
              ),
            ),
          ),
        ),
      ),
    );
  }

  _RoundLook _look(Brightness brightness, Color ink) {
    switch (style) {
      case RoundIconStyle.outline:
        return _RoundLook(
          fill: AppColors.transparent,
          border: AppColors.outline(brightness),
          borderWidth: 1,
          icon: ink,
        );
      case RoundIconStyle.card:
        return _RoundLook(
          fill: AppColors.card(brightness),
          border: AppColors.hairline(brightness),
          borderWidth: 1,
          icon: ink,
        );
      case RoundIconStyle.glass:
        return const _RoundLook(
          fill: AppColors.glassFill,
          border: AppColors.glassBorder,
          borderWidth: 1.5,
          icon: AppColors.white,
        );
      case RoundIconStyle.filled:
        return _RoundLook(
          fill: AppColors.selected(brightness),
          icon: AppColors.onSelected(brightness),
        );
      case RoundIconStyle.close:
        return const _RoundLook(
          fill: AppColors.closeFill,
          border: AppColors.closeBorder,
          borderWidth: 1,
          icon: AppColors.white82,
        );
      case RoundIconStyle.camera:
        return const _RoundLook(
          fill: AppColors.cameraFill,
          border: AppColors.cameraBorder,
          borderWidth: 1,
          icon: AppColors.white,
        );
    }
  }
}

class _RoundLook {
  const _RoundLook({
    required this.fill,
    required this.icon,
    this.border,
    this.borderWidth = 0,
  });

  final Color fill;
  final Color icon;
  final Color? border;
  final double borderWidth;
}
