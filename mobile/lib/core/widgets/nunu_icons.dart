import 'dart:math' as math;

import 'package:flutter/widgets.dart';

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
  phones,
  person,
  bin,
  eye,
  camera,
  cameraOff,
  wifiOff,
  micOff,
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
      ..strokeWidth = 2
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
  NunuGlyph.arrowRight: _svg(
    paths: const ['M5 12h14M13 6l6 6-6 6'],
  ),
  NunuGlyph.arrowLeft: _svg(
    paths: const ['M19 12H5M11 6l-6 6 6 6'],
  ),
  NunuGlyph.chevronRight: _svg(
    paths: const ['m9.500 5.500 6.500 6.500-6.500 6.500'],
  ),
  NunuGlyph.chevronLeft: _svg(
    paths: const ['m14.500 5.500-6.500 6.500 6.500 6.500'],
  ),
  NunuGlyph.close: _svg(paths: const ['M6 6l12 12M18 6 6 18']),
  NunuGlyph.settings: _svg(
    paths: const ['M4 7h9M17 7h3M4 17h3M11 17h9'],
    circles: const [
      _Circle(15, 7, 2.2),
      _Circle(9, 17, 2.2),
    ],
  ),
  NunuGlyph.speaker: _svg(
    paths: const [
      'M11 5 6.5 9H3v6h3.5L11 19z',
      'M15 9a4.5 4.5 0 0 1 0 6',
      'M18 6a8.5 8.5 0 0 1 0 12',
    ],
  ),
  NunuGlyph.speakerMuted: _svg(
    paths: const [
      'M11 5 6.5 9H3v6h3.5L11 19z',
      'M16 9.5 21 14.5M21 9.5 16 14.5',
    ],
  ),
  NunuGlyph.flash: _svg(
    paths: const ['M13 2.5 4.5 13.5H11l-1 8 8.5-11H12z'],
  ),
  NunuGlyph.moon: _svg(
    paths: const ['M20 14.6A8.5 8.5 0 0 1 9.4 4a8.500 8.500 0 1 0 10.600 10.600z'],
  ),
  NunuGlyph.battery: _svg(
    paths: const ['M22 11v2', 'm11.5 9-2.500 3.2h3L9.5 15'],
    rects: const [_Rect(2, 7, 17, 10, 2.5)],
  ),
  NunuGlyph.batteryLow: _svg(
    paths: const ['M22 11v2M5.5 10.5v3'],
    rects: const [_Rect(2, 7, 17, 10, 2.5)],
  ),
  NunuGlyph.globe: _svg(
    paths: const [
      'M3 12h18M12 3c3 2.700 3 15.300 0 18M12 3c-3 2.700-3 15.300 0 18',
    ],
    circles: const [_Circle(12, 12, 9)],
  ),
  NunuGlyph.theme: _svg(
    paths: const ['M12 3v18a9 9 0 0 0 0-18z'],
    fills: const ['M12 3v18a9 9 0 0 0 0-18z'],
    circles: const [_Circle(12, 12, 9)],
  ),
  NunuGlyph.soundBars: _svg(
    paths: const ['M4 10v4M8 6v12M12 3v18M16 7v10M20 10v4'],
  ),
  NunuGlyph.pulse: _svg(paths: const ['M3 12h4l3-7 4 14 3-7h4']),
  NunuGlyph.pip: _svg(
    rects: const [
      _Rect(2.5, 4.5, 19, 15, 3),
      _Rect(11.5, 11.5, 7, 5, 1.2, fill: true),
    ],
  ),
  NunuGlyph.shield: _svg(
    paths: const [
      'M12 3 4.500 6v5.500c0 4.500 3 8 7.500 9.500 4.500-1.500 7.500-5 7.500-9.500V6z',
      'm8.800 12 2.300 2.300 4.200-4.300',
    ],
  ),
  NunuGlyph.phone: _svg(
    paths: const ['M10.500 5.500h3'],
    rects: const [_Rect(6, 2.5, 12, 19, 3)],
  ),
  NunuGlyph.phones: _svg(
    paths: const ['M8.500 12h7'],
    rects: const [
      _Rect(2.5, 6, 6, 12, 1.8),
      _Rect(15.5, 6, 6, 12, 1.8),
    ],
  ),
  NunuGlyph.person: _svg(
    paths: const ['M4.500 20.500c.8-4 3.800-6 7.500-6s6.700 2 7.500 6'],
    circles: const [_Circle(12, 8, 4)],
  ),
  NunuGlyph.bin: _svg(
    paths: const [
      'M4 7h16M9 7V4.500h6V7M6.500 7l1 13h9l1-13M10 11v5M14 11v5',
    ],
  ),
  NunuGlyph.eye: _svg(
    paths: const [
      'M2.500 12S6 5.500 12 5.500 21.500 12 21.500 12 18 18.500 12 18.500 2.500 12 2.500 12z',
    ],
    circles: const [_Circle(12, 12, 3)],
  ),
  NunuGlyph.camera: _svg(
    paths: const ['m15.500 10.500 6-3.500v10l-6-3.500'],
    rects: const [_Rect(2.5, 6, 13, 12, 3)],
  ),
  NunuGlyph.cameraOff: _svg(
    paths: const [
      'M3 3l18 18M9 5h6l1.500 2.500H19a2 2 0 0 1 2 2V16M17 19H5a2 2 0 0 1-2-2V9.500a2 2 0 0 1 2-2h2M9.800 11a3.200 3.200 0 0 0 4.400 4.500',
    ],
  ),
  NunuGlyph.micOff: _svg(
    paths: const [
      'M3 3l18 18M9 9v2a3 3 0 0 0 4.500 2.600M15 10V6a3 3 0 0 0-5.900-.8M6 11a6 6 0 0 0 9.500 4.900M18 11a6 6 0 0 1-.3 1.900M12 17v4M9 21h6',
    ],
  ),
  NunuGlyph.wifiOff: _svg(
    paths: const [
      'M2.500 9a15 15 0 0 1 5-3M11 5a15 15 0 0 1 10.500 4M6 13a10 10 0 0 1 3.500-2.200M14.500 11a10 10 0 0 1 3.500 2M9.500 16.500a5 5 0 0 1 5 0M12 20h.01M3 3l18 18',
    ],
  ),
};

class _Circle {
  const _Circle(this.cx, this.cy, this.r);
  final double cx;
  final double cy;
  final double r;
}

class _Rect {
  const _Rect(this.x, this.y, this.w, this.h, this.rx, {this.fill = false});
  final double x;
  final double y;
  final double w;
  final double h;
  final double rx;
  final bool fill;
}

List<_IconPart> _svg({
  List<String> paths = const [],
  List<String> fills = const [],
  List<_Circle> circles = const [],
  List<_Rect> rects = const [],
}) {
  final parts = <_IconPart>[];
  for (final d in paths) {
    parts.add(_IconPart(_parseSvgPath(d)));
  }
  for (final d in fills) {
    parts.add(_IconPart(_parseSvgPath(d), fill: true));
  }
  for (final c in circles) {
    parts.add(
      _IconPart(
        Path()..addOval(Rect.fromCircle(center: Offset(c.cx, c.cy), radius: c.r)),
      ),
    );
  }
  for (final r in rects) {
    parts.add(
      _IconPart(
        Path()
          ..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(r.x, r.y, r.w, r.h),
              Radius.circular(r.rx),
            ),
          ),
        fill: r.fill,
      ),
    );
  }
  return parts;
}

Path _parseSvgPath(String d) {
  final path = Path();
  final tokens = _tokenize(d);
  var i = 0;
  var cx = 0.0;
  var cy = 0.0;
  var startX = 0.0;
  var startY = 0.0;
  var lastC = Offset.zero;
  var lastCmd = '';

  double next() => double.parse(tokens[i++]);
  bool isCmd(String t) => t.length == 1 && _cmds.contains(t);

  while (i < tokens.length) {
    var cmd = tokens[i];
    if (isCmd(cmd)) {
      i++;
    } else {
      cmd = lastCmd == 'M'
          ? 'L'
          : lastCmd == 'm'
              ? 'l'
              : lastCmd;
    }
    switch (cmd) {
      case 'M':
        cx = next();
        cy = next();
        path.moveTo(cx, cy);
        startX = cx;
        startY = cy;
        lastCmd = 'M';
      case 'm':
        cx += next();
        cy += next();
        path.moveTo(cx, cy);
        startX = cx;
        startY = cy;
        lastCmd = 'm';
      case 'L':
        cx = next();
        cy = next();
        path.lineTo(cx, cy);
        lastCmd = 'L';
      case 'l':
        cx += next();
        cy += next();
        path.lineTo(cx, cy);
        lastCmd = 'l';
      case 'H':
        cx = next();
        path.lineTo(cx, cy);
        lastCmd = 'H';
      case 'h':
        cx += next();
        path.lineTo(cx, cy);
        lastCmd = 'h';
      case 'V':
        cy = next();
        path.lineTo(cx, cy);
        lastCmd = 'V';
      case 'v':
        cy += next();
        path.lineTo(cx, cy);
        lastCmd = 'v';
      case 'C':
        final x1 = next();
        final y1 = next();
        final x2 = next();
        final y2 = next();
        cx = next();
        cy = next();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
        lastC = Offset(x2, y2);
        lastCmd = 'C';
      case 'c':
        final x1 = cx + next();
        final y1 = cy + next();
        final x2 = cx + next();
        final y2 = cy + next();
        cx += next();
        cy += next();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
        lastC = Offset(x2, y2);
        lastCmd = 'c';
      case 'S':
        final x2 = next();
        final y2 = next();
        final x1 = lastCmd == 'C' || lastCmd == 'c' || lastCmd == 'S' || lastCmd == 's'
            ? 2 * cx - lastC.dx
            : cx;
        final y1 = lastCmd == 'C' || lastCmd == 'c' || lastCmd == 'S' || lastCmd == 's'
            ? 2 * cy - lastC.dy
            : cy;
        cx = next();
        cy = next();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
        lastC = Offset(x2, y2);
        lastCmd = 'S';
      case 's':
        final x2 = cx + next();
        final y2 = cy + next();
        final x1 = lastCmd == 'C' || lastCmd == 'c' || lastCmd == 'S' || lastCmd == 's'
            ? 2 * cx - lastC.dx
            : cx;
        final y1 = lastCmd == 'C' || lastCmd == 'c' || lastCmd == 'S' || lastCmd == 's'
            ? 2 * cy - lastC.dy
            : cy;
        cx += next();
        cy += next();
        path.cubicTo(x1, y1, x2, y2, cx, cy);
        lastC = Offset(x2, y2);
        lastCmd = 's';
      case 'A':
      case 'a':
        final rx = next();
        final ry = next();
        final rot = next();
        final large = next() != 0;
        final sweep = next() != 0;
        final x = cmd == 'A' ? next() : cx + next();
        final y = cmd == 'A' ? next() : cy + next();
        _arcTo(path, cx, cy, rx, ry, rot, large, sweep, x, y);
        cx = x;
        cy = y;
        lastCmd = cmd;
      case 'Z':
      case 'z':
        path.close();
        cx = startX;
        cy = startY;
        lastCmd = cmd;
      default:
        i++;
    }
    if (cmd != 'C' && cmd != 'c' && cmd != 'S' && cmd != 's') {
      lastC = Offset(cx, cy);
    }
  }
  return path;
}

const _cmds = {
  'M',
  'm',
  'L',
  'l',
  'H',
  'h',
  'V',
  'v',
  'C',
  'c',
  'S',
  's',
  'Q',
  'q',
  'T',
  't',
  'A',
  'a',
  'Z',
  'z',
};

List<String> _tokenize(String d) {
  final out = <String>[];
  final buf = StringBuffer();
  void flush() {
    if (buf.isEmpty) return;
    out.add(buf.toString());
    buf.clear();
  }

  for (var i = 0; i < d.length; i++) {
    final ch = d[i];
    if (_cmds.contains(ch)) {
      flush();
      out.add(ch);
    } else if (ch == ',' || ch == ' ' || ch == '\n' || ch == '\t') {
      flush();
    } else if (ch == '-' && buf.isNotEmpty && !buf.toString().endsWith('e')) {
      flush();
      buf.write(ch);
    } else {
      buf.write(ch);
    }
  }
  flush();
  return out;
}

void _arcTo(
  Path path,
  double x1,
  double y1,
  double rx,
  double ry,
  double phiDeg,
  bool large,
  bool sweep,
  double x2,
  double y2,
) {
  if (rx == 0 || ry == 0) {
    path.lineTo(x2, y2);
    return;
  }
  rx = rx.abs();
  ry = ry.abs();
  final phi = phiDeg * math.pi / 180;
  final cosPhi = math.cos(phi);
  final sinPhi = math.sin(phi);
  final dx = (x1 - x2) / 2;
  final dy = (y1 - y2) / 2;
  final x1p = cosPhi * dx + sinPhi * dy;
  final y1p = -sinPhi * dx + cosPhi * dy;
  var rxSq = rx * rx;
  var rySq = ry * ry;
  final x1pSq = x1p * x1p;
  final y1pSq = y1p * y1p;
  final lambda = x1pSq / rxSq + y1pSq / rySq;
  if (lambda > 1) {
    final s = math.sqrt(lambda);
    rx *= s;
    ry *= s;
    rxSq = rx * rx;
    rySq = ry * ry;
  }
  final sign = large == sweep ? -1.0 : 1.0;
  var num = rxSq * rySq - rxSq * y1pSq - rySq * x1pSq;
  final den = rxSq * y1pSq + rySq * x1pSq;
  if (num < 0) num = 0;
  final coef = den == 0 ? 0.0 : sign * math.sqrt(num / den);
  final cxp = coef * (rx * y1p / ry);
  final cyp = coef * -(ry * x1p / rx);
  final cx = cosPhi * cxp - sinPhi * cyp + (x1 + x2) / 2;
  final cy = sinPhi * cxp + cosPhi * cyp + (y1 + y2) / 2;
  double angle(double ux, double uy, double vx, double vy) {
    final dot = ux * vx + uy * vy;
    final len = math.sqrt(ux * ux + uy * uy) * math.sqrt(vx * vx + vy * vy);
    var a = math.acos((dot / len).clamp(-1.0, 1.0));
    if (ux * vy - uy * vx < 0) a = -a;
    return a;
  }

  final theta1 = angle(1, 0, (x1p - cxp) / rx, (y1p - cyp) / ry);
  var dTheta = angle(
    (x1p - cxp) / rx,
    (y1p - cyp) / ry,
    (-x1p - cxp) / rx,
    (-y1p - cyp) / ry,
  );
  if (!sweep && dTheta > 0) dTheta -= 2 * math.pi;
  if (sweep && dTheta < 0) dTheta += 2 * math.pi;
  path.arcTo(
    Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2),
    theta1,
    dTheta,
    false,
  );
  if (phi != 0) {
    final matrix = Matrix4.identity()
      ..translateByDouble(cx, cy, 0, 1)
      ..rotateZ(phi)
      ..translateByDouble(-cx, -cy, 0, 1);
    path.transform(matrix.storage);
  }
}
