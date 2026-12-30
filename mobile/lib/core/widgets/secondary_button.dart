import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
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
    final brightness = Theme.of(context).brightness;
    final ink = overCamera ? AppColors.cream : AppColors.ink(brightness);
    return Semantics(
      button: true,
      enabled: enabled && onPressed != null,
      label: label,
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: overCamera ? AppColors.cameraFill : null,
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
              border: Border.all(
                color: overCamera
                    ? AppColors.cameraBorder
                    : AppColors.outline(brightness),
              ),
            ),
            child: Text(label, style: AppTextStyles.secondaryButton(ink)),
          ),
        ),
      ),
    );
  }
}
