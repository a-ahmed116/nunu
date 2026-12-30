import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NunuCard extends StatelessWidget {
  const NunuCard({
    super.key,
    required this.child,
    this.padding,
    this.border,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.card(brightness),
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        border: border == null ? null : Border.all(color: border!),
      ),
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
  }
}

class CardDivider extends StatelessWidget {
  const CardDivider({super.key, this.inset = 16});

  final double inset;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 0,
      width: double.infinity,
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 1,
        maxHeight: 1,
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: inset, end: inset),
          child: SizedBox(
            height: 1,
            width: double.infinity,
            child: ColoredBox(
              color: AppColors.hairline(Theme.of(context).brightness),
            ),
          ),
        ),
      ),
    );
  }
}
