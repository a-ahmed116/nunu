import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'pill_button.dart';

class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return PillButton(
      label: label,
      onPressed: onPressed,
      enabled: enabled,
      fill: palette.secondary,
      ink: palette.onSecondary,
    );
  }
}
