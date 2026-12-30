import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import 'primary_button.dart';
import 'secondary_button.dart';

class ConnectButtons extends StatelessWidget {
  const ConnectButtons({
    super.key,
    this.primaryLabel,
    this.onPrimary,
    required this.secondaryLabel,
    this.onSecondary,
    this.overCamera = false,
  });

  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String secondaryLabel;
  final VoidCallback? onSecondary;
  final bool overCamera;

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
              enabled: onPrimary != null,
            ),
            const SizedBox(height: 16),
          ],
          SecondaryButton(
            label: secondaryLabel,
            onPressed: onSecondary,
            enabled: onSecondary != null,
            overCamera: overCamera,
          ),
        ],
      ),
    );
  }
}
