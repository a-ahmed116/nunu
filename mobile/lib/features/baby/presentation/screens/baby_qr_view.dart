import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/display_text_scale.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/scene_page.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../widgets/baby_qr_card.dart';

class BabyQrView extends StatelessWidget {
  const BabyQrView({
    super.key,
    required this.qr,
    required this.onBack,
    required this.onHide,
  });

  final String qr;
  final VoidCallback onBack;
  final VoidCallback onHide;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ScenePage(
      onBack: onBack,
      hillsTop: 560,
      builder: (scale) => [
        SizedBox(height: designTop(context, 142 * scale)),
        Center(
          child: BabyQrCard(qr: qr, side: math.max(220, 260 * scale)),
        ),
        SizedBox(height: 84 * scale),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: withDisplayTextScale(
            context,
            BalancedText(
              l10n.babyQrTitle,
              textAlign: TextAlign.center,
              style: AppTextStyles.heading(
                AppColors.of(context).onGround,
                24,
                height: 1.4,
              ),
            ),
          ),
        ),
      ],
      actions: [SecondaryButton(label: l10n.hideQr, onPressed: onHide)],
    );
  }
}
