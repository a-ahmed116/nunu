import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'balanced_text.dart';
import 'nunu_sheet.dart';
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
    final media = MediaQuery.of(context);
    return NunuSheet(
      showHandle: false,
      semanticLabel: l10n.endTitle,
      child: MediaQuery(
        data: media.copyWith(
          textScaler: media.textScaler.clamp(maxScaleFactor: 1.3),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: media.size.height - media.padding.top - AppSpacing.xl,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BalancedText(
                    l10n.endTitle,
                    style: AppTextStyles.headline(AppColors.cream),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  BalancedText(
                    body,
                    style: AppTextStyles.secondary(AppColors.white82),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(
                    label: l10n.end,
                    onPressed: onConfirm,
                    overCamera: true,
                    inSheet: true,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  SecondaryButton(
                    label: l10n.keepWatching,
                    onPressed: onKeep,
                    overCamera: true,
                    inSheet: true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
