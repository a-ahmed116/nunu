import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/palette.dart';
import 'design.dart';

const double hillsHeadroom = 50;

class HillsBackground extends StatelessWidget {
  const HillsBackground({super.key, required this.scale, this.role = false});

  final double scale;
  final bool role;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _HillsPainter(
          palette: AppColors.of(context),
          scale: scale,
          role: role,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _HillsPainter extends CustomPainter {
  const _HillsPainter({
    required this.palette,
    required this.scale,
    required this.role,
  });

  final Palette palette;
  final double scale;
  final bool role;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width / designWidth;
    canvas.scale(width, scale);
    const y = hillsHeadroom;
    final bottom = size.height / scale;
    canvas.fill(
      'M-10 ${y}Q90 ${y - 34} 200 ${y - 12}T400 ${y - 26}V${bottom}H-10Z',
      palette.ground,
    );
    canvas.fill(
      'M-10 ${y + 48}Q120 ${y + 20} 400 ${y + 42}V${bottom}H-10Z',
      role ? palette.roleGround : palette.groundFront,
    );
  }

  @override
  bool shouldRepaint(covariant _HillsPainter old) =>
      old.palette != palette || old.scale != scale || old.role != role;
}
