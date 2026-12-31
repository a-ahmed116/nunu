import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/design.dart';

class ScanFrame extends StatelessWidget {
  const ScanFrame({super.key, required this.side});

  final double side;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Center(
            child: CustomPaint(
              size: Size.square(math.min(side, constraints.maxHeight)),
              painter: const _ScanFramePainter(),
            ),
          );
        },
      ),
    );
  }
}

class _ScanFramePainter extends CustomPainter {
  const _ScanFramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 232);
    final path = Path()
      ..moveTo(36, 0)
      ..lineTo(196, 0)
      ..arcToPoint(const Offset(232, 36), radius: const Radius.circular(36))
      ..lineTo(232, 196)
      ..arcToPoint(const Offset(196, 232), radius: const Radius.circular(36))
      ..lineTo(36, 232)
      ..arcToPoint(const Offset(0, 196), radius: const Radius.circular(36))
      ..lineTo(0, 36)
      ..arcToPoint(const Offset(36, 0), radius: const Radius.circular(36))
      ..close();
    final paint = strokePaint(AppColors.amber, 6);
    final metric = path.computeMetrics().first;
    for (var at = -40.0; at < metric.length; at += 217) {
      canvas.drawPath(
        metric.extractPath(math.max(0, at), at + 96),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScanFramePainter oldDelegate) => false;
}
