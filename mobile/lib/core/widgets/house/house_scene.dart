import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/palette.dart';
import 'design.dart';
import 'house_figures.dart';

enum HouseLink { none, ok, broken }

const Rect houseBounds = Rect.fromLTRB(11, 193, 379, 770);

class HouseScene extends StatelessWidget {
  const HouseScene({
    super.key,
    required this.scale,
    this.lit = true,
    this.link = HouseLink.none,
  });

  final double scale;
  final bool lit;
  final HouseLink link;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: houseBounds.size * scale,
        painter: _HousePainter(
          palette: AppColors.of(context),
          lit: lit,
          link: link,
          ltr: Directionality.of(context) == TextDirection.ltr,
        ),
      ),
    );
  }
}

class _HousePainter extends CustomPainter {
  const _HousePainter({
    required this.palette,
    required this.lit,
    required this.link,
    required this.ltr,
  });

  final Palette palette;
  final bool lit;
  final HouseLink link;
  final bool ltr;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / houseBounds.width);
    canvas.translate(-houseBounds.left, -houseBounds.top);
    final flipped = ltr && link != HouseLink.none;
    if (flipped) {
      canvas.translate(designWidth, 0);
      canvas.scale(-1, 1);
    }
    _paintShell(canvas);
    final shift = ltr && !flipped ? 130.0 : 0.0;
    if (lit) _paintCot(canvas, shift * 0.77);
    paintParent(canvas, 130 + shift, 662, 1.12);
    _paintLink(canvas);
  }

  void _paintShell(Canvas canvas) {
    canvas.fill('M22 268 195 204 368 268Z', palette.roof);
    canvas.line('M22 268 195 204 368 268Z', palette.roof, 22);
    canvas.box(34, 264, 322, 506, 14, palette.body);
    _paintRoom(
      canvas,
      278,
      lit ? palette.baby : palette.emptyRoom,
      lit ? palette.babyFloor : palette.emptyFloor,
    );
    _paintRoom(canvas, 522, palette.parent, palette.parentFloor);
  }

  void _paintRoom(Canvas canvas, double y, Color wall, Color floor) {
    canvas.box(48, y, 294, 230, 18, wall);
    canvas.fill(
      'M48 ${y + 178}H342V${y + 212}a18 18 0 0 1-18 18H66a18 18 0 0 1-18-18Z',
      floor,
    );
  }

  void _paintCot(Canvas canvas, double shift) {
    paintBaby(canvas, 112 + shift, 378, 0.95);
    paintCrib(canvas, 50 + shift, 390, 126, 62);
    paintBabyPhone(canvas, 188 + shift, 412);
  }

  void _paintLink(Canvas canvas) {
    if (link == HouseLink.none) return;
    final path = link == HouseLink.ok
        ? 'M200 470V500Q200 514 214 514H272Q286 514 286 528V636'
        : 'M200 470V500Q200 514 214 514H222M286 556V636';
    _dotted(canvas, path);
    if (link == HouseLink.broken) {
      canvas.dot(260, 514, 28, AppColors.broken);
      canvas.line('M250 504l20 20M270 504l-20 20', AppColors.white, 5);
    }
    canvas.box(274, 646, 24, 42, 6, AppColors.ink);
    canvas.box(278, 651, 16, 30, 3, AppColors.phoneScreen);
  }

  void _dotted(Canvas canvas, String d) {
    final paint = strokePaint(AppColors.ink, 5);
    for (final metric in svgMetrics(d)) {
      for (var at = 0.0; at <= metric.length; at += 14) {
        canvas.drawPath(metric.extractPath(at, at + 1), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HousePainter old) =>
      old.palette != palette ||
      old.lit != lit ||
      old.link != link ||
      old.ltr != ltr;
}
