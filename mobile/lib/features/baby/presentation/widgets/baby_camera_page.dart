import 'package:flutter/material.dart';

import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/hill_panel.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/video_surface.dart';

class BabyCameraPage extends StatelessWidget {
  const BabyCameraPage({
    super.key,
    required this.showCamera,
    required this.panel,
    this.preview,
    this.mood = MoonMood.asleep,
    this.overlay,
  });

  final bool showCamera;
  final Widget? preview;
  final MoonMood mood;
  final List<Widget> panel;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (showCamera) VideoSurface(preview: preview, early: true),
        Align(
          alignment: Alignment.bottomCenter,
          child: HillPanel(
            crest: MoonFace(radius: 28, mood: mood, style: MoonStyle.badge),
            crestSize: 62,
            crestLift: 8,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                24,
                5,
                24,
                32 + bottomExtra(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: panel,
              ),
            ),
          ),
        ),
        ?overlay,
      ],
    );
  }
}
