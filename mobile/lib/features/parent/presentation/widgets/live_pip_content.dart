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
        final moon = 17 * scale;
        return ClipRRect(
          borderRadius: BorderRadius.circular(22 * scale),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: EdgeInsets.all(border),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22 * scale - border),
                  child: VideoSurface(preview: video),
                ),
              ),
              Positioned(
                left: border,
                bottom: border + 4 * scale,
                width: 152 * scale,
                height: 64 * scale,
                child: ClipRect(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (crying)
                        Positioned(
                          left: -4 * scale,
                          top: -38 * scale,
                          width: 160 * scale,
                          height: 160 * scale,
                          child: RepaintBoundary(
                            child: SoundArcs(
                              pairs: 2,
                              radii: [38 * scale, 52 * scale],
                              color: AppColors.amber,
                            ),
                          ),
                        ),
                      Positioned(
                        left: 76 * scale - moon * 1.1,
                        top: 42 * scale - moon * 1.1,
                        child: RepaintBoundary(
                          child: MoonFace(
                            radius: moon,
                            mood: liveMood(status),
                            style: MoonStyle.badge,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: color, width: border),
                  borderRadius: BorderRadius.circular(22 * scale),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
