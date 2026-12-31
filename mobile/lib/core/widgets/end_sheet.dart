import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'always_dark.dart';
import 'balanced_text.dart';
import 'hill_sheet.dart';
import 'house/moon_face.dart';
import 'primary_button.dart';
import 'secondary_button.dart';

class EndSheet extends StatelessWidget {
  const EndSheet({
    super.key,
    required this.body,
    required this.onConfirm,
    required this.onKeep,
  });

  final String body;
  final VoidCallback onConfirm;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlwaysDark(
      child: Material(
        type: MaterialType.transparency,
        child: HillSheet(
          semanticLabel: l10n.endTitle,
          crest: const MoonFace(radius: 32, style: MoonStyle.badge),
          crestSize: 72,
          crestLift: 10,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 52),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BalancedText(
                  l10n.endTitle,
                  style: AppTextStyles.heading(
                    AppColors.cream,
                    25,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 7),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: BalancedText(
                    body,
                    style: AppTextStyles.copy(
                      AppColors.liveSecondary,
                      16,
                      height: 1.6,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 34),
                PrimaryButton(label: l10n.keepWatching, onPressed: onKeep),
                const SizedBox(height: 16),
                SecondaryButton(label: l10n.end, onPressed: onConfirm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
