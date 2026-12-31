import 'package:flutter/material.dart';

import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/video_surface.dart';
import '../bloc/live_state.dart';

class LivePipContent extends StatelessWidget {
  const LivePipContent({super.key, required this.status, this.video});

  final LiveStatus status;
  final Widget? video;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        VideoSurface(preview: video),
        EdgeRim(
          state: switch (status) {
            LiveStatus.quiet ||
            LiveStatus.reconnecting ||
            LiveStatus.videoPaused => EdgeRimState.pipQuiet,
            LiveStatus.crying => EdgeRimState.pipCrying,
            LiveStatus.lost ||
            LiveStatus.cameraStopped ||
            LiveStatus.microphoneStopped => EdgeRimState.pipLost,
          },
        ),
      ],
    );
  }
}
