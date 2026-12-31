import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/display_text_scale.dart';
import '../theme/large_text.dart';
import 'nunu_icons.dart';
import 'round_icon_button.dart';

class ScreenBar extends StatelessWidget {
  const ScreenBar({
    super.key,
    required this.backLabel,
    required this.title,
    required this.onBack,
    this.onTitleLongPress,
  });

  final String backLabel;
  final String title;
  final VoidCallback onBack;
  final VoidCallback? onTitleLongPress;

  @override
  Widget build(BuildContext context) {
    final ink = AppColors.ink(Theme.of(context).brightness);
    final back = RoundIconButton(
      glyph: Directionality.of(context) == TextDirection.rtl
          ? NunuGlyph.arrowRight
          : NunuGlyph.arrowLeft,
      semanticLabel: backLabel,
      onPressed: onBack,
      style: RoundIconStyle.card,
    );
    final titleText = withDisplayTextScale(
      context,
      GestureDetector(
        onLongPress: onTitleLongPress,
        child: Text(
          title,
          style: AppTextStyles.title(ink).copyWith(height: 48 / 28),
        ),
      ),
    );
    if (context.largeText) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(alignment: AlignmentDirectional.centerStart, child: back),
          const SizedBox(height: 8),
          titleText,
        ],
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
      child: Row(
        children: [
          back,
          const SizedBox(width: AppSpacing.lg),
          Expanded(child: titleText),
        ],
      ),
    );
  }
}
