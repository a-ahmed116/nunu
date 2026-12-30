import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'nunu_icons.dart';
import 'round_icon_button.dart';

class ScreenBar extends StatelessWidget {
  const ScreenBar({
    super.key,
    required this.backGlyph,
    required this.backLabel,
    required this.title,
    required this.titleStyle,
    required this.onBack,
  });

  final NunuGlyph backGlyph;
  final String backLabel;
  final String title;
  final TextStyle titleStyle;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final back = RoundIconButton(
      glyph: backGlyph,
      semanticLabel: backLabel,
      onPressed: onBack,
      style: RoundIconStyle.card,
    );
    if (large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: back,
          ),
          const SizedBox(height: 8),
          Text(title, style: titleStyle),
        ],
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSpacing.minTouch),
      child: Row(
        children: [
          back,
          const SizedBox(width: AppSpacing.lg),
          Expanded(child: Text(title, style: titleStyle)),
        ],
      ),
    );
  }
}
