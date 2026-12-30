import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'nunu_tap.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.overCamera = false,
    this.inSheet = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  final bool overCamera;
  final bool inSheet;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final fill = overCamera ? AppColors.cream : AppColors.selected(brightness);
    final ink = overCamera ? AppColors.inkOnCream : AppColors.onSelected(brightness);
    return NunuTap(
      label: label,
      onPressed: onPressed,
      enabled: enabled,
      child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Container(
            constraints: BoxConstraints(minHeight: inSheet ? 56 : 64),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
            ),
            child: Text(
              label,
              style: inSheet
                  ? AppTextStyles.sheetButton(ink)
                  : AppTextStyles.button(ink),
              textAlign: TextAlign.center,
            ),
          ),
        ),
    );
  }
}
