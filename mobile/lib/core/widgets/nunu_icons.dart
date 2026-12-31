import 'package:flutter/widgets.dart';

import 'svg_path.dart';

enum NunuGlyph {
  arrowRight,
  arrowLeft,
  chevronRight,
  chevronLeft,
  chevronForward,
  close,
  settings,
  speaker,
  speakerMuted,
  flash,
  moon,
  battery,
  batteryLow,
  globe,
  theme,
  soundBars,
  pulse,
  pip,
  shield,
  phone,
  person,
  bin,
  eye,
}

class NunuIcon extends StatelessWidget {
  const NunuIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    required this.color,
  });

  final NunuGlyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final resolved = _resolve(glyph, Directionality.of(context));
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _NunuIconPainter(glyph: resolved, color: color),
      ),
    );
  }

  static NunuGlyph _resolve(NunuGlyph glyph, TextDirection direction) {
    if (glyph != NunuGlyph.chevronForward) return glyph;
    return direction == TextDirection.rtl
        ? NunuGlyph.chevronLeft
        : NunuGlyph.chevronRight;
  }
}

class _NunuIconPainter extends CustomPainter {
  const _NunuIconPainter({required this.glyph, required this.color});

  final NunuGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / 24;
    canvas.save();
    canvas.scale(scale);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = glyph == NunuGlyph.battery || glyph == NunuGlyph.batteryLow
          ? 2
          : 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (final part in _parts[glyph]!) {
      if (part.fill) {
        canvas.drawPath(part.path, fill);
      } else {
        canvas.drawPath(part.path, stroke);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _NunuIconPainter oldDelegate) {
    return oldDelegate.glyph != glyph || oldDelegate.color != color;
  }
}

class _IconPart {
  const _IconPart(this.path, {this.fill = false});
  final Path path;
  final bool fill;
}

final Map<NunuGlyph, List<_IconPart>> _parts = {
  NunuGlyph.arrowRight: _svg(const ['M5 12h14M13 6l6 6-6 6']),
  NunuGlyph.arrowLeft: _svg(const ['M19 12H5M11 6l-6 6 6 6']),
  NunuGlyph.chevronRight: _svg(const ['M9.5 6l6 6-6 6']),
  NunuGlyph.chevronLeft: _svg(const ['M14.5 6 8.5 12l6 6']),
  NunuGlyph.close: _svg(const ['M6 6l12 12M18 6 6 18']),
  NunuGlyph.settings: _svg(
    const ['M4 8h8M17 8h3M4 16h3M12 16h8'],
    circles: const [_Circle(14.5, 8, 2.4), _Circle(9.5, 16, 2.4)],
  ),
  NunuGlyph.speaker: _svg(const [
    'M4 10v4h3.5L12 18V6L7.5 10Z',
    'M15.5 9.5q2 2.5 0 5M18 7.5q3.6 4.5 0 9',
  ]),
  NunuGlyph.speakerMuted: _svg(const [
    'M4 10v4h3.5L12 18V6L7.5 10Z',
    'M16 10l4 4M20 10l-4 4',
  ]),
  NunuGlyph.flash: _svg(const ['M13 3 6 13.5h5L10 21l8-11h-5.4Z']),
  NunuGlyph.moon: _svg(const [
    'M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10Z',
  ]),
  NunuGlyph.battery: _svg(
    const ['M21 11v2'],
    rects: const [_Rect(3, 7.5, 15, 9, 3)],
  ),
  NunuGlyph.batteryLow: _svg(
    const ['M21 11v2M6 10.5v3'],
    rects: const [_Rect(3, 7.5, 15, 9, 3)],
  ),
  NunuGlyph.globe: _svg(
    const ['M3.5 12h17M12 3.5c5 5 5 12 0 17-5-5-5-12 0-17'],
    circles: const [_Circle(12, 12, 8.5)],
  ),
  NunuGlyph.theme: _svg(
    const ['M12 3.5v17M15 5v14M18 7v10'],
    circles: const [_Circle(12, 12, 8.5)],
  ),
  NunuGlyph.soundBars: _svg(const ['M4 10v4M8 7v10M12 4v16M16 8v8M20 10v4']),
  NunuGlyph.pulse: _svg(const ['M3 12h4l3-7 4 14 3-7h4']),
  NunuGlyph.pip: _svg(
    const ['M13 13h5v3h-5z'],
    rects: const [_Rect(3, 5, 18, 14, 3)],
  ),
  NunuGlyph.shield: _svg(const [
    'M12 3l7.5 3v5.5c0 4.5-3 7.5-7.5 9.5-4.5-2-7.5-5-7.5-9.5V6Z',
    'M9 12l2 2 4-4',
  ]),
  NunuGlyph.phone: _svg(
    const ['M11 18h2'],
    rects: const [_Rect(7, 3, 10, 18, 2.5)],
  ),
  NunuGlyph.person: _svg(
    const ['M5 20c0-8 14-8 14 0'],
    circles: const [_Circle(12, 8, 3.8)],
  ),
  NunuGlyph.bin: _svg(const ['M5 7h14M9 7V4h6v3M7 7l1 13h8l1-13']),
  NunuGlyph.eye: _svg(
    const ['M2.5 12c5-8.5 14-8.5 19 0-5 8.5-14 8.5-19 0Z'],
    circles: const [_Circle(12, 12, 2.8)],
  ),
};

class _Circle {
  const _Circle(this.cx, this.cy, this.r);
  final double cx;
  final double cy;
  final double r;
}

class _Rect {
  const _Rect(this.x, this.y, this.w, this.h, this.rx);
  final double x;
  final double y;
  final double w;
  final double h;
  final double rx;
}

List<_IconPart> _svg(
  List<String> paths, {
  List<_Circle> circles = const [],
  List<_Rect> rects = const [],
}) {
  return [
    for (final d in paths) _IconPart(svgPath(d)),
    for (final c in circles)
      _IconPart(
        Path()
          ..addOval(Rect.fromCircle(center: Offset(c.cx, c.cy), radius: c.r)),
      ),
    for (final r in rects)
      _IconPart(
        Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(r.x, r.y, r.w, r.h),
              Radius.circular(r.rx),
            ),
          ),
      ),
  ];
}
