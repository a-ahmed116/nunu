import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class NunuMark extends StatelessWidget {
  const NunuMark({
    super.key,
    required this.height,
    required this.semanticLabel,
  });

  final double height;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Semantics(
      image: true,
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          width: height * 670 / 410,
          height: height,
          child: CustomPaint(
            painter: _NunuMarkPainter(
              mint: AppColors.mint(brightness),
              ink: AppColors.ink(brightness),
              ground: AppColors.ground(brightness),
            ),
          ),
        ),
      ),
    );
  }
}

class _NunuMarkPainter extends CustomPainter {
  const _NunuMarkPainter({
    required this.mint,
    required this.ink,
    required this.ground,
  });

  final Color mint;
  final Color ink;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 670, size.height / 410);
    canvas.translate(-177, -299);

    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    void strokeArc(
      Offset from,
      Offset to,
      double radius,
      Paint paint, {
      required bool clockwise,
    }) {
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..arcToPoint(to, radius: Radius.circular(radius), clockwise: clockwise);
      canvas.drawPath(path, paint);
    }

    canvas.drawCircle(const Offset(512, 512), 165, Paint()..color = ink);
    strokeArc(
      const Offset(411.35, 525.2),
      const Offset(480.65, 525.2),
      34.65,
      stroke(ground, 18.975),
      clockwise: false,
    );
    strokeArc(
      const Offset(543.35, 525.2),
      const Offset(612.65, 525.2),
      34.65,
      stroke(ground, 18.975),
      clockwise: false,
    );
    strokeArc(
      const Offset(495.5, 589.55),
      const Offset(528.5, 589.55),
      16.5,
      stroke(ground, 17.0775),
      clockwise: false,
    );

    final curl = Path()
      ..moveTo(512, 409.7)
      ..cubicTo(462.5, 388.25, 475.7, 300.8, 525.2, 310.7)
      ..cubicTo(558.2, 317.3, 551.6, 355.25, 523.55, 351.95);
    canvas.drawPath(curl, stroke(ink, 20.8725));
    final soundPaint = stroke(mint, 40);
    strokeArc(
      const Offset(706.8238295504348, 380.5896676843745),
      const Offset(706.8238295504348, 643.4103323156255),
      235,
      soundPaint,
      clockwise: true,
    );
    strokeArc(
      const Offset(317.17617044956523, 380.5896676843745),
      const Offset(317.17617044956523, 643.4103323156255),
      235,
      soundPaint,
      clockwise: false,
    );
    strokeArc(
      const Offset(773.1468353548381, 335.85423540671474),
      const Offset(773.1468353548381, 688.1457645932853),
      315,
      soundPaint,
      clockwise: true,
    );
    strokeArc(
      const Offset(250.85316464516188, 335.85423540671474),
      const Offset(250.85316464516188, 688.1457645932853),
      315,
      soundPaint,
      clockwise: false,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NunuMarkPainter oldDelegate) {
    return oldDelegate.mint != mint ||
        oldDelegate.ink != ink ||
        oldDelegate.ground != ground;
  }
}
