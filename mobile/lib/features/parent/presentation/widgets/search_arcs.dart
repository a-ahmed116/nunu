import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class SearchArcs extends StatelessWidget {
  const SearchArcs({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SearchArcsPainter(scale: scale),
      child: const SizedBox.expand(),
    );
  }
}

class _SearchArcsPainter extends CustomPainter {
  const _SearchArcsPainter({required this.scale});

  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(
      size.width / 2 - 4 * scale,
      size.height / 2 - 13.5 * scale,
    );
    const radii = [100.0, 135.0, 170.0];
    const opacities = [0.50, 0.30, 0.15];
    const sweep = 76 * math.pi / 180;
    for (var i = 0; i < radii.length; i++) {
      final paint = Paint()
        ..color = AppColors.cream.withValues(alpha: opacities[i])
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      final radius = radii[i] * scale;
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawArc(rect, -sweep / 2, sweep, false, paint);
      canvas.drawArc(rect, math.pi - sweep / 2, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SearchArcsPainter oldDelegate) =>
      oldDelegate.scale != scale;
}
