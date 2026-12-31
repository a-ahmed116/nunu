import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design.dart';

class SoundArcs extends StatelessWidget {
  const SoundArcs({
    super.key,
    required this.pairs,
    required this.radii,
    required this.color,
    this.from = -62,
    this.to = -24,
    this.both = true,
    this.drift = 0,
  });

  final double pairs;
  final List<double> radii;
  final Color color;
  final double from;
  final double to;
  final bool both;
  final double drift;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: pairs),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 200),
        builder: (context, value, _) {
          return CustomPaint(
            painter: _ArcsPainter(
              pairs: value,
              radii: radii,
              color: color,
              from: from,
              to: to,
              both: both,
              drift: drift,
              mirrored:
                  !both && Directionality.of(context) == TextDirection.ltr,
            ),
          );
        },
      ),
    );
  }
}

class _ArcsPainter extends CustomPainter {
  const _ArcsPainter({
    required this.pairs,
    required this.radii,
    required this.color,
    required this.from,
    required this.to,
    required this.both,
    required this.drift,
    required this.mirrored,
  });

  final double pairs;
  final List<double> radii;
  final Color color;
  final double from;
  final double to;
  final bool both;
  final double drift;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    if (mirrored) canvas.scale(-1, 1);
    final sweep = (to - from) * math.pi / 180;
    for (var i = 0; i < radii.length; i++) {
      final shown = (pairs - i).clamp(0.0, 1.0);
      if (shown == 0) continue;
      final pulse = drift == 0
          ? 1.0
          : 0.55 + 0.45 * math.cos(2 * math.pi * (drift - i / radii.length));
      final opacity = (1 - 0.25 * i) * shown * pulse;
      final paint = strokePaint(color.withValues(alpha: opacity), 5);
      final rect = Rect.fromCircle(center: Offset.zero, radius: radii[i]);
      canvas.drawArc(rect, from * math.pi / 180, sweep, false, paint);
      if (both) {
        canvas.drawArc(rect, math.pi - to * math.pi / 180, sweep, false, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ArcsPainter old) =>
      old.pairs != pairs ||
      old.color != color ||
      old.drift != drift ||
      old.mirrored != mirrored;
}
