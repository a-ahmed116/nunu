import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/nunu_icons.dart';

class PrivacyPoint extends StatelessWidget {
  const PrivacyPoint({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
  });

  final NunuGlyph icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: NunuIcon(icon, size: 22, color: palette.ink),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BalancedText(
                title,
                style: AppTextStyles.copy(
                  palette.ink,
                  16,
                  weight: 600,
                  height: 1.5,
                ),
              ),
              BalancedText(
                body,
                style: AppTextStyles.copy(
                  palette.sub,
                  14,
                  weight: 400,
                  height: 1.55,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
