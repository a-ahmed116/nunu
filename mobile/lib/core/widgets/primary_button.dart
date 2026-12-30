import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.overCamera = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool enabled;
  final bool overCamera;

  @override
  Widget build(BuildContext context) {
    final fill = overCamera ? AppColors.cream : AppColors.selected(Theme.of(context).brightness);
    final ink = overCamera ? AppColors.inkOnCream : AppColors.onSelected(Theme.of(context).brightness);
    return Semantics(
      button: true,
      enabled: enabled && onPressed != null,
      label: label,
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Container(
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
            ),
            child: Text(label, style: AppTextStyles.button(ink)),
          ),
        ),
      ),
    );
  }
}
