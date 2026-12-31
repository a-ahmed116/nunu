import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/page_back_button.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/video_surface.dart';
import '../widgets/baby_camera_scrims.dart';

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
    final bottom = MediaQuery.paddingOf(context).bottom + 14 > 48
        ? MediaQuery.paddingOf(context).bottom + 14
        : 48.0;
    return AlwaysDark(
      child: Material(
        color: AppColors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (cameraOk) ...[
              Positioned.fill(child: VideoSurface(preview: preview)),
              const BabyCameraScrims(bottomHeight: 320),
            ],
            Positioned(
              left: 24,
              right: 24,
              bottom: bottom + 56 + 24,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BalancedText(
                    cameraOk ? l10n.ready : l10n.cameraStopped,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.display(
                      cameraOk ? AppColors.inkDark : AppColors.redDark,
                    ),
                  ),
                  if (cameraOk) ...[
                    const SizedBox(height: 8),
                    BalancedText(
                      l10n.babyWaitingBody,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.secondary(AppColors.white82),
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: bottom,
              child: SecondaryButton(
                label: l10n.qrCode,
                onPressed: onQr,
                overCamera: true,
              ),
            ),
            const EdgeRim(state: EdgeRimState.waiting),
            PageBackButton(onPressed: onBack),
          ],
        ),
      ),
    );
  }
}
