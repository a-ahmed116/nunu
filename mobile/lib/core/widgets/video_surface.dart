import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class VideoSurface extends StatelessWidget {
  const VideoSurface({super.key, this.preview});

  final Widget? preview;

  @override
  Widget build(BuildContext context) {
    final preview = this.preview;
    if (preview == null) {
      return const ColoredBox(color: AppColors.black);
    }
    return preview;
  }
}
