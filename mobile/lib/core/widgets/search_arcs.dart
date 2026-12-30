import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class SearchArcs extends StatelessWidget {
  const SearchArcs({super.key});

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: CustomPaint(
        painter: _SearchArcsPainter(),
        child: SizedBox.expand(),
      ),
    );
  }
}

class _SearchArcsPainter extends CustomPainter {
  const _SearchArcsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2 - 4, size.height / 2 - 13.5);
    const radii = [100.0, 135.0, 170.0];
    const opacities = [0.50, 0.30, 0.15];
    const sweep = 76 * math.pi / 180;
    for (var i = 0; i < radii.length; i++) {
      final paint = Paint()
        ..color = AppColors.cream.withValues(alpha: opacities[i])
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      final rect = Rect.fromCircle(center: center, radius: radii[i]);
      canvas.drawArc(rect, -sweep / 2, sweep, false, paint);
      canvas.drawArc(rect, math.pi - sweep / 2, sweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _SearchArcsPainter oldDelegate) => false;
}
