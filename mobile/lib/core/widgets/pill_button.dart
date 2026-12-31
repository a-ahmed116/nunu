import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'nunu_tap.dart';

class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.fill,
    required this.ink,
    this.enabled = true,
    this.height = AppSpacing.buttonHeight,
    this.size = 17,
    this.weight = 600,
    this.padding = 16,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color fill;
  final Color ink;
  final bool enabled;
  final double height;
  final double size;
  final double weight;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return NunuTap(
      label: label,
      onPressed: onPressed,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : 0.4,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          padding: EdgeInsets.symmetric(horizontal: padding, vertical: 8),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
          ),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              style: AppTextStyles.copy(ink, size, weight: weight),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
