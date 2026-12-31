import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NunuCard extends StatelessWidget {
  const NunuCard({
    super.key,
    required this.child,
    this.padding,
    this.radius = AppSpacing.cardRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.of(context).card,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
  }
}
