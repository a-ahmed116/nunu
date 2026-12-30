import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

class EdgeRimGeometry {
  Size size = Size.zero;
  double radius = 0;
  final Map<(double, double), Path> paths = {};
  final Map<(double, double), ui.PathMetric> metrics = {};

  void ensure(Size nextSize, double nextRadius) {
    if (size == nextSize && radius == nextRadius) return;
    size = nextSize;
    radius = nextRadius;
    paths.clear();
    metrics.clear();
  }

  Path path(double inset, double corner) {
    final key = (inset, corner);
    return paths.putIfAbsent(key, () => _rimPath(size, inset, corner));
  }

  ui.PathMetric metric(double inset, double corner) {
    final key = (inset, corner);
    return metrics.putIfAbsent(
      key,
      () => path(inset, corner).computeMetrics().first,
    );
  }
}

Path _rimPath(Size size, double inset, double radius) {
  final left = inset;
  final top = inset;
  final right = size.width - inset;
  final bottom = size.height - inset;
  final r = math.min(radius, math.min(right - left, bottom - top) / 2);
  final cx = size.width / 2;
  final path = Path()..moveTo(cx, bottom);
  path.lineTo(left + r, bottom);
  path.arcToPoint(
    Offset(left, bottom - r),
    radius: Radius.circular(r),
    clockwise: true,
  );
  path.lineTo(left, top + r);
  path.arcToPoint(
    Offset(left + r, top),
    radius: Radius.circular(r),
    clockwise: true,
  );
  path.lineTo(right - r, top);
  path.arcToPoint(
    Offset(right, top + r),
    radius: Radius.circular(r),
    clockwise: true,
  );
  path.lineTo(right, bottom - r);
  path.arcToPoint(
    Offset(right - r, bottom),
    radius: Radius.circular(r),
    clockwise: true,
  );
  path.lineTo(cx, bottom);
  path.close();
  return path;
}
