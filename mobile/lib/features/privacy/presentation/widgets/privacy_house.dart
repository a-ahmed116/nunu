import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class PrivacyHouse extends StatelessWidget {
  const PrivacyHouse({super.key, required this.semanticLabel});

  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: 240,
        height: 132,
        child: CustomPaint(
          painter: _PrivacyHousePainter(
            brightness: Theme.of(context).brightness,
          ),
        ),
      ),
    );
  }
}

class _PrivacyHousePainter extends CustomPainter {
  const _PrivacyHousePainter({required this.brightness});

  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final scaleX = size.width / 240;
    final scaleY = size.height / 132;
    canvas.save();
    canvas.scale(scaleX, scaleY);

    final ink = AppColors.ink(brightness);
    final mint = AppColors.mint(brightness);
    final softStroke = Paint()
      ..color = ink.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final inkStroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final mintStroke = Paint()
      ..color = mint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final mintFill = Paint()
      ..color = mint
      ..style = PaintingStyle.fill;

    final walls = Path()
      ..moveTo(22, 58)
      ..lineTo(22, 120)
      ..arcToPoint(
        const Offset(30, 128),
        radius: const Radius.circular(8),
        clockwise: false,
      )
      ..lineTo(210, 128)
      ..arcToPoint(
        const Offset(218, 120),
        radius: const Radius.circular(8),
        clockwise: false,
      )
      ..lineTo(218, 58);
    canvas.drawPath(walls, softStroke);

    final roof = Path()
      ..moveTo(8, 64)
      ..lineTo(120, 4)
      ..lineTo(232, 64);
    canvas.drawPath(roof, softStroke);

    final leftPhone = RRect.fromRectAndRadius(
      const Rect.fromLTWH(52, 54, 36, 62),
      const Radius.circular(8),
    );
    final rightPhone = RRect.fromRectAndRadius(
      const Rect.fromLTWH(152, 54, 36, 62),
      const Radius.circular(8),
    );
    canvas.drawRRect(leftPhone, inkStroke);
    canvas.drawRRect(rightPhone, inkStroke);
    canvas.drawCircle(const Offset(70, 66), 3.5, inkStroke);

    canvas.drawLine(const Offset(165, 60), const Offset(175, 60), inkStroke);

    canvas.drawLine(const Offset(63, 92), const Offset(63, 100), softStroke);
    canvas.drawLine(const Offset(70, 86), const Offset(70, 106), softStroke);
    canvas.drawLine(const Offset(77, 92), const Offset(77, 100), softStroke);

    canvas.drawLine(const Offset(160, 86), const Offset(180, 86), softStroke);
    canvas.drawLine(const Offset(164, 94), const Offset(176, 94), softStroke);

    canvas.drawLine(const Offset(96, 85), const Offset(144, 85), mintStroke);
    canvas.drawCircle(const Offset(96, 85), 4, mintFill);
    canvas.drawCircle(const Offset(144, 85), 4, mintFill);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PrivacyHousePainter oldDelegate) {
    return oldDelegate.brightness != brightness;
  }
}