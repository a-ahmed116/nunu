import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'design.dart';

class Stars extends StatelessWidget {
  const Stars({super.key, required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    if (!AppColors.of(context).stars) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _StarsPainter(scale: scale),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _StarsPainter extends CustomPainter {
  const _StarsPainter({required this.scale});

  final double scale;

  static const _stars = [
    (40.0, 216.0, 6.0),
    (92.0, 232.0, 4.0),
    (300.0, 190.0, 4.0),
    (24.0, 300.0, 4.0),
    (376.0, 330.0, 5.0),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(scale);
    for (final (x, y, r) in _stars) {
      canvas.fill(
        'M$x ${y - r}Q$x $y ${x + r} ${y}Q$x $y $x ${y + r}'
        'Q$x $y ${x - r} ${y}Q$x $y $x ${y - r}Z',
        AppColors.star,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarsPainter old) => old.scale != scale;
}
