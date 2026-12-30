import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/video_surface.dart';
import '../bloc/baby_state.dart';

class BabyLiveView extends StatelessWidget {
  const BabyLiveView({
    super.key,
    required this.state,
    required this.onEnd,
    this.preview,
  });

  final BabyState state;
  final VoidCallback onEnd;
  final Widget? preview;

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
            VideoSurface(preview: preview),
            if (state.glow)
              ColoredBox(color: AppColors.glow.withValues(alpha: 0.4)),
            const Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 150,
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xC7000000),
                        Color(0x8C000000),
                        Color(0x00000000),
                      ],
                      stops: [0, 0.6, 1],
                    ),
                  ),
                ),
              ),
            ),
            const Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: 220,
                width: double.infinity,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Color(0xD1000000),
                        Color(0x99000000),
                        Color(0x00000000),
                      ],
                      stops: [0, 0.55, 1],
                    ),
                  ),
                ),
              ),
            ),
            PositionedDirectional(
              start: 28,
              end: 28,
              top: 56,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 32),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      l10n.connected,
                      style: AppTextStyles.status(AppColors.white),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _timer(state.timer),
                      textDirection: TextDirection.ltr,
                      style: AppTextStyles.timer(AppColors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.phonesWatching(state.watcherCount),
                        textAlign: TextAlign.end,
                        style: AppTextStyles.secondary(AppColors.white86),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: bottom + 76,
              child: Text(
                l10n.screenOffHint,
                textAlign: TextAlign.center,
                style: AppTextStyles.secondary(AppColors.white82)
                    .copyWith(height: 26 / 16),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              bottom: bottom,
              child: SecondaryButton(
                label: l10n.end,
                onPressed: onEnd,
                overCamera: true,
              ),
            ),
            const EdgeRim(state: EdgeRimState.babyLive),
          ],
        ),
      ),
    );
  }
}

String _timer(Duration timer) {
  final hours = timer.inHours;
  final minutes = timer.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = timer.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}
