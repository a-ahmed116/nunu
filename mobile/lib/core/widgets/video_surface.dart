import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class VideoSurface extends StatelessWidget {
  const VideoSurface({super.key, this.preview});

  final ImageProvider? preview;

  @override
  Widget build(BuildContext context) {
    final image = preview;
    if (image == null) {
      return const ColoredBox(color: AppColors.black);
    }
    return Image(image: image, fit: BoxFit.cover);
  }
}
