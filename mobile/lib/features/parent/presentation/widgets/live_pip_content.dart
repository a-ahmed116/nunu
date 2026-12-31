import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/house/sound_arcs.dart';
import '../../../../core/widgets/video_surface.dart';
import '../bloc/live_state.dart';
import 'live_mood.dart';

class LivePipContent extends StatelessWidget {
  const LivePipContent({super.key, required this.status, this.video});

  final LiveStatus status;
  final Widget? video;

  @override
  Widget build(BuildContext context) {
    final crying = status == LiveStatus.crying;
    final (color, border) = switch (status) {
      LiveStatus.crying => (AppColors.amber, 5.0),
      LiveStatus.lost || LiveStatus.cameraStopped => (AppColors.fault, 5.0),
      _ => (AppColors.moonQuiet, 3.0),
    };
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = constraints.maxWidth / 158;
        return Stack(
          fit: StackFit.expand,
          children: [
            VideoSurface(preview: video),
            Positioned(
              left: 0,
              right: 0,
              bottom: border + 26 * scale - 40 * scale,
              height: 80 * scale,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (crying)
                    Positioned.fill(
                      child: SoundArcs(
                        pairs: 2,
                        radii: [38 * scale, 52 * scale],
                        color: AppColors.amber,
                      ),
                    ),
                  MoonFace(
                    radius: 17 * scale,
                    mood: liveMood(status),
                    style: MoonStyle.badge,
                  ),
                ],
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: color, width: border),
                borderRadius: BorderRadius.circular(22 * scale),
              ),
            ),
          ],
        );
      },
    );
  }
}
