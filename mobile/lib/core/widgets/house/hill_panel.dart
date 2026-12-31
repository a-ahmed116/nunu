import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'design.dart';

class HillPanel extends StatelessWidget {
  const HillPanel({
    super.key,
    required this.crest,
    required this.crestSize,
    required this.crestLift,
    required this.child,
    this.edge,
  });

  final Widget crest;
  final double crestSize;
  final double crestLift;
  final Widget child;
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _HillPainter(top: crestLift + crestSize / 2, edge: edge),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: crestSize, child: Center(child: crest)),
          Flexible(child: child),
        ],
      ),
    );
  }
}

class _HillPainter extends CustomPainter {
  const _HillPainter({required this.top, this.edge});

  final double top;
  final Color? edge;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / designWidth;
    final rise = 34 * scale;
    final curve = Path()
      ..moveTo(0, top + rise)
      ..quadraticBezierTo(
        size.width / 2,
        top - rise,
        size.width,
        top + rise,
      );
    final body = Path.from(curve)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(body, Paint()..color = AppColors.panel);
    final color = edge;
    if (color != null) {
      canvas.drawPath(
        curve,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HillPainter old) =>
      old.top != top || old.edge != edge;
}
