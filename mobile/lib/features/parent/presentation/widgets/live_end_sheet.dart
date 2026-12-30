import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/nunu_sheet.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import 'live_sheet_body.dart';

class LiveEndSheet extends StatelessWidget {
  const LiveEndSheet({
    super.key,
    required this.onConfirm,
    required this.onKeep,
  });

  final VoidCallback onConfirm;
  final VoidCallback onKeep;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return NunuSheet(
      showHandle: false,
      semanticLabel: l10n.endTitle,
      child: LiveSheetBody(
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
                l10n.endBody,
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
    );
  }
}
