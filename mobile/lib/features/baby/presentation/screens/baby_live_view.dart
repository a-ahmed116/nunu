import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/time/time_labels.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/balanced_text.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/video_surface.dart';
import '../bloc/baby_state.dart';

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
    final bottom = MediaQuery.paddingOf(context).bottom + 14 > 48
        ? MediaQuery.paddingOf(context).bottom + 14
        : 48.0;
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
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (!state.glow && !state.lamp) ...[
                VideoSurface(preview: preview),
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
              ],
              PositionedDirectional(
                start: 28,
                end: 28,
                top: 56,
                child: _LiveStatus(
                  connected: l10n.connected,
                  timer: timerLabel(state.timer),
                  watching: l10n.phonesWatching(state.watcherCount),
                  dark: state.lamp,
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: bottom + 76,
                child: BalancedText(
                  l10n.screenOffHint,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.secondary(
                    state.lamp ? AppColors.inkOnCream : AppColors.white82,
                  ).copyWith(height: 26 / 16),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                bottom: bottom,
                child: Theme(
                  data: state.lamp ? AppTheme.light() : Theme.of(context),
                  child: SecondaryButton(
                    label: l10n.end,
                    onPressed: onEnd,
                    overCamera: !state.lamp,
                  ),
                ),
              ),
              const EdgeRim(state: EdgeRimState.babyLive),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveStatus extends StatelessWidget {
  const _LiveStatus({
    required this.connected,
    required this.timer,
    required this.watching,
    required this.dark,
  });

  final String connected;
  final String timer;
  final String watching;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final ink = dark ? AppColors.inkOnCream : AppColors.white;
    final connectedStyle = AppTextStyles.status(ink);
    final timerStyle = AppTextStyles.timer(ink);
    final watchingStyle = AppTextStyles.secondary(
      dark ? AppColors.inkOnCream : AppColors.white86,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final fits = _fits(
          context,
          constraints.maxWidth,
          connectedStyle,
          timerStyle,
          watchingStyle,
        );
        final connectedText = Text(connected, style: connectedStyle);
        final timerText = Text(
          timer,
          textDirection: TextDirection.ltr,
          style: timerStyle,
        );
        final watchingText = Text(
          watching,
          textAlign: TextAlign.end,
          style: watchingStyle,
        );
        if (fits) {
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 32),
            child: Row(
              children: [
                connectedText,
                const SizedBox(width: 12),
                timerText,
                const SizedBox(width: 12),
                Expanded(child: watchingText),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [connectedText, const SizedBox(width: 12), timerText],
            ),
            watchingText,
          ],
        );
      },
    );
  }

  bool _fits(
    BuildContext context,
    double maxWidth,
    TextStyle connectedStyle,
    TextStyle timerStyle,
    TextStyle watchingStyle,
  ) {
    if (!maxWidth.isFinite) return true;
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    double width(String text, TextStyle style, TextDirection textDirection) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: textDirection,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      return painter.width;
    }

    final used =
        width(connected, connectedStyle, direction) +
        12 +
        width(timer, timerStyle, TextDirection.ltr) +
        12 +
        width(watching, watchingStyle, direction);
    return used <= maxWidth;
  }
}
