import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';

class GroundBelow extends StatelessWidget {
  const GroundBelow({super.key, required this.top, required this.child});

  final double top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GroundPainter(
        top: top,
        color: AppColors.of(context).groundFront,
      ),
      child: child,
    );
  }
}

class _GroundPainter extends CustomPainter {
  const _GroundPainter({required this.top, required this.color});

  final double top;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (top >= size.height) return;
    canvas.drawRect(
      Rect.fromLTRB(0, top, size.width, size.height),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _GroundPainter old) =>
      old.top != top || old.color != color;
}
