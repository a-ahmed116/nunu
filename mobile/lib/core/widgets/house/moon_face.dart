import 'package:flutter/material.dart';

import 'moon_painter.dart';

enum MoonMood { asleep, awake, sad, crying, waiting, lost }

enum MoonStyle { sky, badge, outline }

enum MoonProp { none, cameraMask, networkMask, earmuffs }

class MoonFace extends StatefulWidget {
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
  State<MoonFace> createState() => _MoonFaceState();
}

class _MoonFaceState extends State<MoonFace> {
  var _face = 0;

  @override
  void didUpdateWidget(MoonFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood ||
        oldWidget.style != widget.style ||
        oldWidget.prop != widget.prop) {
      _face++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final side =
        2 * widget.radius * (widget.style == MoonStyle.badge ? 1.1 : 1);
    return ExcludeSemantics(
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        child: CustomPaint(
          key: ValueKey(_face),
          size: Size.square(side),
          painter: MoonPainter(
            mood: widget.mood,
            style: widget.style,
            prop: widget.prop,
          ),
        ),
      ),
    );
  }
}
