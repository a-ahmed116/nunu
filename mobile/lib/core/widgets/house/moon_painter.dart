import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'design.dart';
import 'moon_face.dart';
import 'moon_props.dart';

class MoonPainter extends CustomPainter {
  const MoonPainter({
    required this.mood,
    required this.style,
    required this.prop,
  });

  final MoonMood mood;
  final MoonStyle style;
  final MoonProp prop;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 2 / (style == MoonStyle.badge ? 66 : 60));
    switch (style) {
      case MoonStyle.sky:
        _paintSky(canvas);
      case MoonStyle.badge:
        _paintBadge(canvas);
      case MoonStyle.outline:
        _paintOutline(canvas);
    }
    paintMoonProp(canvas, prop);
  }

  void _paintSky(Canvas canvas) {
    canvas.dot(0, 0, 60, AppColors.moon);
    canvas.fill(
      'M36-48A60 60 0 1 1-48 36 66 66 0 0 0 36-48Z',
      AppColors.moonShade.withValues(alpha: 0.45),
    );
    final cheek = AppColors.cheek.withValues(alpha: 0.6);
    canvas.dot(-34, 12, 8, cheek);
    canvas.dot(34, 12, 8, cheek);
    if (mood == MoonMood.asleep) {
      canvas.line('M-24-4q8 9 16 0M8-4q8 9 16 0', AppColors.ink, 4);
      canvas.line('M-6 16q6 6 12 0', AppColors.ink, 4);
      return;
    }
    canvas.dot(-16, -4, 4.5, AppColors.ink);
    canvas.dot(16, -4, 4.5, AppColors.ink);
    canvas.line(
      mood == MoonMood.sad ? 'M-8 19q8-7 16 0' : 'M-9 14q9 9 18 0',
      AppColors.ink,
      4,
    );
  }

  void _paintBadge(Canvas canvas) {
    final (color, face) = switch (mood) {
      MoonMood.asleep || MoonMood.awake => (
        AppColors.moonQuiet,
        'M-26-4q9 10 18 0M8-4q9 10 18 0M-7 18q7 6 14 0',
      ),
      MoonMood.crying => (
        AppColors.amber,
        'M-26-10l14 8-14 8M26-10l-14 8 14 8',
      ),
      MoonMood.lost || MoonMood.sad => (
        AppColors.moonLost,
        'M-24-10l12 12M-12-10l-12 12M12-10l12 12M24-10l-12 12M-10 26q10-10 20 0',
      ),
      MoonMood.waiting => (
        AppColors.moonWaiting,
        'M-24-2h14M10-2h14M-8 20h16',
      ),
    };
    canvas.dot(0, 0, 66, AppColors.panel);
    canvas.dot(0, 0, 60, color);
    canvas.line(face, AppColors.ink, 6);
    if (mood == MoonMood.crying) {
      final mouth = Rect.fromCenter(
        center: const Offset(0, 24),
        width: 24,
        height: 28,
      );
      canvas.drawOval(mouth, Paint()..color = AppColors.ink);
      canvas.drawOval(mouth, strokePaint(AppColors.ink, 6));
    }
  }

  void _paintOutline(Canvas canvas) {
    canvas.drawCircle(Offset.zero, 60, strokePaint(AppColors.dimMoon, 4.5));
    canvas.line(
      'M-30-6q10.5 12 21 0M9-6q10.5 12 21 0M-9 24q9 7.5 18 0',
      AppColors.dimMoon,
      4.5,
    );
  }

  @override
  bool shouldRepaint(covariant MoonPainter old) =>
      old.mood != mood || old.style != style || old.prop != prop;
}
