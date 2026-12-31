import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/house/sound_arcs.dart';
import '../bloc/live_state.dart';
import 'live_mood.dart';

class LiveMoon extends StatelessWidget {
  const LiveMoon({
    super.key,
    required this.state,
    required this.level,
    this.radius = 24,
  });

  final LiveState state;
  final ValueListenable<double> level;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: ValueListenableBuilder<double>(
              valueListenable: level,
              builder: (context, value, _) {
                final loud = value.clamp(0.0, 1.0);
                final pairs = switch (state.status) {
                  LiveStatus.crying => 1 + 3 * loud,
                  LiveStatus.quiet when state.pictureShown => loud,
                  _ => 0.0,
                };
                return SoundArcs(
                  pairs: pairs,
                  radii: const [38, 52, 66, 80],
                  color: AppColors.amber,
                );
              },
            ),
          ),
        ),
        RepaintBoundary(
          child: MoonFace(
            radius: radius,
            mood: liveMood(state.status, pictureShown: state.pictureShown),
            style: MoonStyle.badge,
          ),
        ),
      ],
    );
  }
}

class LiveMoonButton extends StatelessWidget {
  const LiveMoonButton({
    super.key,
    required this.state,
    required this.level,
    required this.onOpen,
  });

  final LiveState state;
  final ValueListenable<double> level;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final open = onOpen;
    return Semantics(
      button: true,
      enabled: open != null,
      label: AppLocalizations.of(context).nightLog,
      onTap: open,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        onVerticalDragEnd: (details) {
          if ((details.primaryVelocity ?? 0) < 0) open?.call();
        },
        child: SizedBox.square(
          dimension: 56,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              LiveMoon(state: state, level: level),
              if (state.unseenEvents)
                const PositionedDirectional(
                  top: 2,
                  end: 2,
                  width: 10,
                  height: 10,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.amber,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
