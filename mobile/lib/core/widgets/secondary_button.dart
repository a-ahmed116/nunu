import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'nunu_tap.dart';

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
    return NunuTap(
      label: label,
      onPressed: onPressed,
      enabled: enabled,
      child: Opacity(
          opacity: enabled ? 1 : 0.4,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: overCamera ? AppColors.cameraFill : null,
              borderRadius: BorderRadius.circular(AppSpacing.pillRadius),
              border: Border.all(
                color: overCamera
                    ? AppColors.cameraBorder
                    : AppColors.outline(brightness),
              ),
            ),
            child: Text(
              label,
              style: AppTextStyles.secondaryButton(ink),
              textAlign: TextAlign.center,
            ),
          ),
        ),
    );
  }
}
