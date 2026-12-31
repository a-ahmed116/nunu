import 'dart:math' as math;

import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../svg_path.dart';

const double designWidth = 390;
const double designHeight = 844;
const double designTopInset = 47;
const double designBottomInset = 34;

double designTop(BuildContext context, double y) =>
    math.max(0, MediaQuery.paddingOf(context).top + y - designTopInset);

double bottomExtra(BuildContext context) =>
    math.max(0, MediaQuery.paddingOf(context).bottom - designBottomInset);

extension DesignCanvas on Canvas {
  void fill(String d, Color color) => drawPath(svgPath(d), Paint()..color = color);

  void line(String d, Color color, double width) =>
      drawPath(svgPath(d), strokePaint(color, width));

  void box(double x, double y, double w, double h, double r, Color color) {
    drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      Paint()..color = color,
    );
  }

  void dot(double x, double y, double r, Color color) =>
      drawCircle(Offset(x, y), r, Paint()..color = color);
}

Paint strokePaint(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Iterable<PathMetric> svgMetrics(String d) => svgPath(d).computeMetrics();
