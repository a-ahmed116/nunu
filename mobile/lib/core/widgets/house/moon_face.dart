import 'package:flutter/material.dart';

import 'moon_painter.dart';

enum MoonMood { asleep, awake, sad, crying, waiting, lost }

enum MoonStyle { sky, badge, outline }

enum MoonProp { none, cameraMask, networkMask, earmuffs }

class MoonFace extends StatelessWidget {
  const MoonFace({
    super.key,
    required this.radius,
    this.mood = MoonMood.asleep,
    this.style = MoonStyle.sky,
    this.prop = MoonProp.none,
  });

  final double radius;
  final MoonMood mood;
  final MoonStyle style;
  final MoonProp prop;

  @override
  Widget build(BuildContext context) {
    final side = 2 * radius * (style == MoonStyle.badge ? 1.1 : 1);
    return ExcludeSemantics(
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        child: CustomPaint(
          key: ValueKey((mood, style, prop)),
          size: Size.square(side),
          painter: MoonPainter(mood: mood, style: style, prop: prop),
        ),
      ),
    );
  }
}
