import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../session/domain/torch_state.dart';
import '../bloc/live_state.dart';

const _rowShadow = [
  Shadow(offset: Offset(0, 1), blurRadius: 4, color: Color(0xB3000000)),
];

bool liveFault(LiveStatus status) {
  return status == LiveStatus.lost ||
      status == LiveStatus.cameraStopped ||
      status == LiveStatus.microphoneStopped;
}

String liveTimer(Duration timer) {
  final hours = timer.inHours;
  final minutes = timer.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = timer.inSeconds.remainder(60).toString().padLeft(2, '0');
  return '$hours:$minutes:$seconds';
}

String liveClock(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

class LiveScrims extends StatelessWidget {
  const LiveScrims({super.key});

  @override
  Widget build(BuildContext context) {
    return const Stack(
      fit: StackFit.expand,
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: 130,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x57000000),
                    Color(0x47000000),
                    Color(0x00000000),
                  ],
                  stops: [0, 84 / 130, 1],
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: 170,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Color(0x4D000000),
                    Color(0x33000000),
                    Color(0x00000000),
                  ],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class LiveStatusRow extends StatelessWidget {
  const LiveStatusRow({super.key, required this.state});

  final LiveState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final centre = top + 21 > 68 ? top + 21 : 68.0;
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final scaler = scale > 1.15
        ? const TextScaler.linear(1.15)
        : MediaQuery.textScalerOf(context);
    final word = switch (state.status) {
      LiveStatus.quiet => l10n.quiet,
      LiveStatus.crying => l10n.crying,
      LiveStatus.reconnecting => l10n.reconnecting,
      LiveStatus.lost => l10n.lost,
      LiveStatus.cameraStopped => l10n.cameraStopped,
      LiveStatus.microphoneStopped => l10n.microphoneStopped,
    };
    final wordColor = switch (state.status) {
      LiveStatus.crying => AppColors.amberDark,
      LiveStatus.lost ||
      LiveStatus.cameraStopped ||
      LiveStatus.microphoneStopped => AppColors.redDark,
      _ => AppColors.cream,
    };
    final showBattery =
        state.battery != null &&
        state.status != LiveStatus.lost &&
        state.status != LiveStatus.reconnecting &&
        state.status != LiveStatus.microphoneStopped;
    final batteryColor = state.batteryLow
        ? AppColors.amberDark
        : AppColors.white82;
    return PositionedDirectional(
      start: 26,
      end: 82,
      top: centre - 16,
      height: 32,
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: Row(
          children: [
            Flexible(
              child: Text(
                word,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.status(wordColor).copyWith(
                  shadows: _rowShadow,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              liveTimer(state.timer),
              textDirection: TextDirection.ltr,
              style: AppTextStyles.timer(AppColors.white82).copyWith(
                shadows: _rowShadow,
              ),
            ),
            if (showBattery) ...[
              const SizedBox(width: 12),
              NunuIcon(
                state.batteryLow ? NunuGlyph.batteryLow : NunuGlyph.battery,
                size: 18,
                color: batteryColor,
              ),
              const SizedBox(width: 4),
              Text(
                '${state.battery!.round()}%',
                textDirection: TextDirection.ltr,
                style: AppTextStyles.timer(batteryColor).copyWith(
                  shadows: _rowShadow,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LiveCloseButton extends StatelessWidget {
  const LiveCloseButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final centre = top + 21 > 68 ? top + 21 : 68.0;
    return PositionedDirectional(
      end: 26,
      top: centre - 24,
      child: RoundIconButton(
        glyph: NunuGlyph.close,
        semanticLabel: AppLocalizations.of(context).close,
        onPressed: onPressed,
        size: 44,
        iconSize: 20,
        style: RoundIconStyle.close,
      ),
    );
  }
}

class LiveHandle extends StatelessWidget {
  const LiveHandle({
    super.key,
    required this.unseen,
    required this.onOpen,
  });

  final bool unseen;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final centreFromBottom = 82 + 54.0;
    final bottomPad = bottom > 34 ? bottom : 34.0;
    return Positioned(
      left: 0,
      right: 0,
      bottom: centreFromBottom - 24 + (bottomPad - 34),
      height: 48,
      child: Center(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < 0) onOpen();
          },
          child: Semantics(
            button: true,
            label: AppLocalizations.of(context).nightLog,
            child: SizedBox(
              width: 96,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const SizedBox(
                    width: 36,
                    height: 4,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0x8CFFFFFF),
                        borderRadius: BorderRadius.all(Radius.circular(2)),
                      ),
                    ),
                  ),
                  if (unseen)
                    const PositionedDirectional(
                      end: 8,
                      child: SizedBox(
                        width: 7,
                        height: 7,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.amberDark,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LiveControls extends StatelessWidget {
  const LiveControls({
    super.key,
    required this.state,
    required this.onSound,
    required this.onFlash,
    required this.onNight,
  });

  final LiveState state;
  final VoidCallback onSound;
  final VoidCallback onFlash;
  final VoidCallback onNight;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final centreFromBottom = bottom + 48 > 82 ? bottom + 48 : 82.0;
    final reconnecting = state.status == LiveStatus.reconnecting;
    final flashReady = state.torch != TorchState.none;
    return Positioned(
      left: 0,
      right: 0,
      bottom: centreFromBottom - 30,
      height: 60,
      child: Opacity(
        opacity: reconnecting ? 0.4 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 69),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              RoundIconButton(
                glyph: state.soundOn
                    ? NunuGlyph.speaker
                    : NunuGlyph.speakerMuted,
                semanticLabel: l10n.sound,
                onPressed: reconnecting ? null : onSound,
                size: 60,
                iconSize: 28,
                style: state.soundOn
                    ? RoundIconStyle.filled
                    : RoundIconStyle.glass,
                enabled: !reconnecting,
              ),
              RoundIconButton(
                glyph: NunuGlyph.flash,
                semanticLabel: l10n.flashlight,
                onPressed: reconnecting || !flashReady ? null : onFlash,
                size: 60,
                iconSize: 28,
                style: state.torch == TorchState.on
                    ? RoundIconStyle.filled
                    : RoundIconStyle.glass,
                enabled: !reconnecting && flashReady,
              ),
              RoundIconButton(
                glyph: NunuGlyph.moon,
                semanticLabel: l10n.nightMode,
                onPressed: reconnecting ? null : onNight,
                size: 60,
                iconSize: 28,
                style: state.nightOn
                    ? RoundIconStyle.filled
                    : RoundIconStyle.glass,
                enabled: !reconnecting,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LiveFaultBar extends StatelessWidget {
  const LiveFaultBar({
    super.key,
    required this.state,
    required this.onStopAlarm,
  });

  final LiveState state;
  final VoidCallback onStopAlarm;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lost = state.status == LiveStatus.lost;
    final time = state.lastPictureTime;
    final message = lost && time != null
        ? l10n.lastPicture(liveClock(time))
        : l10n.checkBabyPhone;
    return Stack(
      children: [
        Positioned(
          left: 26,
          right: 26,
          top: 688,
          child: Text(
            message,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.body(AppColors.cream).copyWith(
              height: 28 / 17,
              shadows: _rowShadow,
            ),
          ),
        ),
        if (state.alarmOn)
          Positioned(
            left: 28,
            right: 28,
            top: 730,
            child: PrimaryButton(
              label: l10n.stopAlarm,
              onPressed: onStopAlarm,
              overCamera: true,
            ),
          ),
      ],
    );
  }
}
