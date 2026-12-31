import 'dart:math' as math;

import 'package:flutter/painting.dart';

Path svgPath(String d) {
  final path = Path();
  final tokens = _tokenize(d);
  var i = 0;
  var cx = 0.0;
  var cy = 0.0;
  var startX = 0.0;
  var startY = 0.0;
  var lastC = Offset.zero;
  var lastQ = Offset.zero;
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
      case 'Q':
      case 'q':
        final relative = cmd == 'q';
        final x1 = (relative ? cx : 0) + next();
        final y1 = (relative ? cy : 0) + next();
        final x = (relative ? cx : 0) + next();
        final y = (relative ? cy : 0) + next();
        path.quadraticBezierTo(x1, y1, x, y);
        lastQ = Offset(x1, y1);
        cx = x;
        cy = y;
        lastCmd = cmd;
      case 'T':
        final smooth = 'QqT'.contains(lastCmd);
        final x1 = smooth ? 2 * cx - lastQ.dx : cx;
        final y1 = smooth ? 2 * cy - lastQ.dy : cy;
        cx = next();
        cy = next();
        path.quadraticBezierTo(x1, y1, cx, cy);
        lastQ = Offset(x1, y1);
        lastCmd = 'T';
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
