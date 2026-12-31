import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../widgets/baby_camera_page.dart';

class BabyWaitingView extends StatelessWidget {
  const BabyWaitingView({
    super.key,
    required this.onBack,
    required this.onQr,
    this.preview,
    this.cameraOk = true,
  });

  final VoidCallback onBack;
  final VoidCallback onQr;
  final Widget? preview;
  final bool cameraOk;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlwaysDark(
      child: Material(
        color: AppColors.black,
        child: BabyCameraPage(
          showCamera: cameraOk,
          preview: preview,
          mood: cameraOk ? MoonMood.asleep : MoonMood.lost,
          overlay: PageBackButton(onPressed: onBack),
          panel: [
            BalancedText(
              cameraOk ? l10n.ready : l10n.cameraStopped,
              textAlign: TextAlign.center,
              style: AppTextStyles.heading(
                cameraOk ? AppColors.cream : AppColors.fault,
                25,
                height: 1.3,
              ),
            ),
            if (cameraOk) ...[
              const SizedBox(height: 2),
              BalancedText(
                l10n.babyWaitingBody,
                textAlign: TextAlign.center,
                style: AppTextStyles.copy(
                  AppColors.liveSecondary,
                  16,
                  height: 1.5,
                ),
              ),
            ],
            const SizedBox(height: 20),
            SecondaryButton(label: l10n.qrCode, onPressed: onQr),
          ],
        ),
      ),
    );
  }
}
