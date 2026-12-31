import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/time/time_labels.dart';
import '../bloc/live_state.dart';

class LiveLostLines extends StatelessWidget {
  const LiveLostLines({super.key, required this.state});

  final LiveState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final time = state.lastPictureTime;
    return Column(
      children: [
        if (time != null) ...[
          Text(
            l10n.lastPicture(clockLabel(time)),
            textAlign: TextAlign.center,
            style: AppTextStyles.heading(AppColors.cream, 22, height: 1.3),
          ),
          const SizedBox(height: 7),
        ],
        Text(
          state.status == LiveStatus.lost
              ? l10n.checkWifi
              : l10n.checkBabyPhone,
          textAlign: TextAlign.center,
          style: AppTextStyles.copy(AppColors.cream, 16, height: 1.3),
        ),
      ],
    );
  }
}
