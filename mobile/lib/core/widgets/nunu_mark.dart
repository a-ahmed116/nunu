import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class NunuMark extends StatelessWidget {
  const NunuMark({super.key, required this.semanticLabel});

  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final markHeight = brightness == Brightness.light ? 42.0 : 52.0;
    final mark = SizedBox(
      width: markHeight * 634 / 604,
      height: markHeight,
      child: CustomPaint(painter: const _NunuMarkPainter()),
    );
    return Semantics(
      image: true,
      label: semanticLabel,
      child: ExcludeSemantics(
        child: brightness == Brightness.light
            ? Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.ground(Brightness.dark),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: mark,
              )
            : mark,
      ),
    );
  }
}

class _NunuMarkPainter extends CustomPainter {
  const _NunuMarkPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 634, size.height / 604);
    canvas.translate(-195, -210);
    canvas.translate(512, 512);
    canvas.scale(0.9, 0.9);
    canvas.translate(-516, -520);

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
      required bool largeArc,
    }) {
      final path = Path()
        ..moveTo(from.dx, from.dy)
        ..arcToPoint(
          to,
          radius: Radius.circular(radius),
          clockwise: clockwise,
          largeArc: largeArc,
        );
      canvas.drawPath(path, paint);
    }

    final moon = Path()
      ..moveTo(828.3, 553.6)
      ..arcToPoint(
        const Offset(523.9, 190.9),
        radius: const Radius.circular(330),
        clockwise: true,
        largeArc: true,
      )
      ..arcToPoint(
        const Offset(828.3, 553.6),
        radius: const Radius.circular(272),
        clockwise: false,
        largeArc: true,
      )
      ..close();
    final ink = AppColors.ink(Brightness.dark);
    final ground = AppColors.ground(Brightness.dark);
    canvas.drawPath(moon, Paint()..color = ink);
    canvas.drawPath(moon, stroke(ink, 10)..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(const Offset(566, 474), 156, Paint()..color = ink);
    strokeArc(
      const Offset(470.8, 486.5),
      const Offset(536.4, 486.5),
      32.8,
      stroke(ground, 17.9),
      clockwise: false,
      largeArc: false,
    );
    strokeArc(
      const Offset(595.6, 486.5),
      const Offset(661.2, 486.5),
      32.8,
      stroke(ground, 17.9),
      clockwise: false,
      largeArc: false,
    );
    strokeArc(
      const Offset(550.4, 547.3),
      const Offset(581.6, 547.3),
      15.6,
      stroke(ground, 16.1),
      clockwise: false,
      largeArc: false,
    );

    final curl = Path()
      ..moveTo(566, 377.3)
      ..cubicTo(519.2, 357, 531.7, 274.3, 578.5, 283.7)
      ..cubicTo(609.7, 289.9, 603.4, 325.8, 576.9, 322.7);
    canvas.drawPath(curl, stroke(ink, 19.7));
    final soundPaint = stroke(AppColors.logoGold, 34);
    strokeArc(
      const Offset(700.2, 298.2),
      const Offset(783.9, 477.6),
      218,
      soundPaint,
      clockwise: true,
      largeArc: false,
    );
    strokeArc(
      const Offset(740.8, 246.2),
      const Offset(849.8, 479.9),
      284,
      soundPaint,
      clockwise: true,
      largeArc: false,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NunuMarkPainter oldDelegate) => false;
}
