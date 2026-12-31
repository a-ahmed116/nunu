import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/time/time_labels.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../bloc/live_state.dart';

class LiveStatusRow extends StatelessWidget {
  const LiveStatusRow({super.key, required this.state});

  final LiveState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final word = switch (state.status) {
      LiveStatus.quiet => state.pictureShown ? l10n.quiet : l10n.connecting,
      LiveStatus.crying => l10n.crying,
      LiveStatus.reconnecting => l10n.reconnecting,
      LiveStatus.lost => l10n.lost,
      LiveStatus.cameraStopped => l10n.cameraStopped,
      LiveStatus.videoPaused => l10n.videoPaused,
      LiveStatus.noSound => l10n.noBabySound,
    };
    final wordColor = switch (state.status) {
      LiveStatus.crying ||
      LiveStatus.videoPaused ||
      LiveStatus.noSound => AppColors.amber,
      LiveStatus.lost || LiveStatus.cameraStopped => AppColors.fault,
      _ => AppColors.cream,
    };
    final battery =
        state.status == LiveStatus.lost ||
            state.status == LiveStatus.reconnecting
        ? null
        : state.battery;
    final batteryColor = state.batteryLow
        ? AppColors.amber
        : AppColors.liveSecondary;
    final detail = AppTextStyles.copy(
      AppColors.liveSecondary,
      14,
      weight: 400,
      tabular: true,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                word,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.heading(wordColor, 17, height: 1.4),
              ),
            ),
            const SizedBox(width: 16),
            Text(
              timerLabel(state.timer),
              textDirection: TextDirection.ltr,
              style: detail,
            ),
            if (battery != null) ...[
              const SizedBox(width: 16),
              Row(
                textDirection: TextDirection.ltr,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${battery.round()}%',
                    textDirection: TextDirection.ltr,
                    style: detail.copyWith(color: batteryColor),
                  ),
                  const SizedBox(width: 5),
                  NunuIcon(
                    state.batteryLow ? NunuGlyph.batteryLow : NunuGlyph.battery,
                    size: 18,
                    color: batteryColor,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
