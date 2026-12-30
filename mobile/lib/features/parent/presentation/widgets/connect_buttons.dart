import 'package:flutter/material.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/secondary_button.dart';

class ConnectButtons extends StatelessWidget {
  const ConnectButtons({
    super.key,
    this.primaryLabel,
    this.onPrimary,
    this.primaryEnabled = true,
    required this.secondaryLabel,
    this.onSecondary,
  });

  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final bool primaryEnabled;
  final String secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        bottom + 14 > 48 ? bottom + 14 : 48,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (primaryLabel != null) ...[
            PrimaryButton(
              label: primaryLabel!,
              onPressed: onPrimary,
              enabled: primaryEnabled,
            ),
            const SizedBox(height: 16),
          ],
          SecondaryButton(
            label: secondaryLabel,
            onPressed: onSecondary,
            enabled: onSecondary != null,
          ),
        ],
      ),
    );
  }
}
