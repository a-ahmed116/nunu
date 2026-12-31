import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/time/time_labels.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../bloc/baby_state.dart';
import '../widgets/baby_camera_page.dart';

class BabyLiveView extends StatelessWidget {
  const BabyLiveView({
    super.key,
    required this.state,
    required this.onEnd,
    required this.onTap,
    this.preview,
  });

  final BabyState state;
  final VoidCallback onEnd;
  final VoidCallback onTap;
  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final detail = AppTextStyles.copy(AppColors.cream, 15, tabular: true);
    return AlwaysDark(
      child: Material(
        color: state.lamp
            ? AppColors.lamp
            : state.glow
            ? AppColors.glow
            : AppColors.black,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: onTap,
          child: BabyCameraPage(
            showCamera: !state.glow && !state.lamp,
            preview: preview,
            panel: [
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 14,
                children: [
                  Text(
                    l10n.connected,
                    style: AppTextStyles.heading(AppColors.cream, 20),
                  ),
                  Text(
                    timerLabel(state.timer),
                    textDirection: TextDirection.ltr,
                    style: detail,
                  ),
                  Text(
                    l10n.phonesWatching(state.watcherCount),
                    style: detail,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              BalancedText(
                l10n.screenOffHint,
                textAlign: TextAlign.center,
                style: AppTextStyles.copy(
                  AppColors.liveSecondary,
                  14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 18),
              SecondaryButton(label: l10n.end, onPressed: onEnd),
            ],
          ),
        ),
      ),
    );
  }
}
