import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'edge_rim.dart';
import 'edge_rim_geometry.dart';

class EdgeRimPainter extends CustomPainter {
  EdgeRimPainter({
    required this.from,
    required this.to,
    required this.fade,
    required this.loop,
    required this.level,
    required this.radius,
    required this.reduceMotion,
    required this.cache,
  }) : super(repaint: Listenable.merge([fade, loop, level]));

  final Map<EdgeRimState, double> from;
  final EdgeRimState to;
  final Animation<double> fade;
  final Animation<double> loop;
  final ValueNotifier<double> level;
  final double radius;
  final bool reduceMotion;
  final EdgeRimGeometry cache;

  @override
  void paint(Canvas canvas, Size size) {
    cache.ensure(size, radius);
    final loopValue = reduceMotion ? 0.0 : loop.value;
    final sound = level.value;
    final t = fade.value;
    final opacities = <EdgeRimState, double>{};
    if (t >= 1) {
      opacities[to] = 1;
    } else {
      for (final entry in from.entries) {
        opacities[entry.key] = entry.value * (1 - t);
      }
      opacities[to] = (opacities[to] ?? 0) + t;
    }
    for (final entry in opacities.entries) {
      _paintState(canvas, size, entry.key, entry.value, loopValue, sound);
    }
  }

  void _paintState(
    Canvas canvas,
    Size size,
    EdgeRimState state,
    double opacity,
    double t,
    double sound,
  ) {
    if (opacity <= 0) return;
    final fading = opacity < 0.999;
    if (fading) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = AppColors.white.withValues(alpha: opacity),
      );
    }
    switch (state) {
      case EdgeRimState.quiet:
        _quiet(canvas, size, t, sound, bars: true, stroke: 3, lineInset: 7.5);
      case EdgeRimState.crying:
        _crying(canvas, size, t, stroke: 6);
      case EdgeRimState.reconnecting:
        _reconnecting(canvas, size, t);
      case EdgeRimState.lost:
        _lost(canvas, size, stroke: 6, lineInset: 9, gap: 96);
      case EdgeRimState.waiting:
        _plain(
          canvas,
          size,
          color: AppColors.creamWait,
          stroke: 2,
          inset: 6,
          corner: radius,
          opacity: _waitOpacity(t),
        );
      case EdgeRimState.found:
        _plain(
          canvas,
          size,
          color: AppColors.foundLine,
          stroke: 1.5,
          inset: 6,
          corner: radius,
        );
        _crown(canvas, size);
      case EdgeRimState.attention:
        _gapped(canvas, size, color: AppColors.amberDark, stroke: 4, gap: 96);
      case EdgeRimState.searching:
        _plain(
          canvas,
          size,
          color: AppColors.searchLine,
          stroke: 1.5,
          inset: 6,
          corner: radius,
        );
      case EdgeRimState.babyLive:
        _babyLive(canvas, size, t, sound);
      case EdgeRimState.dim:
        _plain(
          canvas,
          size,
          color: AppColors.dimRim,
          stroke: 1,
          inset: 6,
          corner: radius,
        );
      case EdgeRimState.pipQuiet:
        _quiet(canvas, size, t, sound, bars: false, stroke: 3, lineInset: 3);
      case EdgeRimState.pipCrying:
        _plain(
          canvas,
          size,
          color: AppColors.amberDark,
          stroke: 5,
          inset: 2.5,
          corner: 16,
        );
      case EdgeRimState.pipLost:
        _lost(canvas, size, stroke: 5, lineInset: 2.5, gap: 28);
    }
    if (fading) canvas.restore();
  }

  double _waitOpacity(double t) {
    final wave = (math.sin(t * math.pi * 2 - math.pi / 2) + 1) / 2;
    return 0.4 + 0.6 * (1 - wave);
  }

  void _plain(
    Canvas canvas,
    Size size, {
    required Color color,
    required double stroke,
    required double inset,
    required double corner,
    double opacity = 1,
  }) {
    canvas.drawPath(
      cache.path(inset, corner),
      Paint()
        ..color = color.withValues(alpha: color.a * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _quiet(
    Canvas canvas,
    Size size,
    double t,
    double sound, {
    required bool bars,
    required double stroke,
    required double lineInset,
  }) {
    canvas.drawPath(
      cache.path(lineInset, lineInset == 7.5 ? radius - 1.5 : radius),
      Paint()
        ..color = AppColors.mintDark.withValues(alpha: bars ? 0.85 : 1)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.round,
    );
    if (!bars) return;
    const rest = [6.0, 5.0, 5.6, 4.6, 5.4, 4.4, 4.8, 4.0];
    final metric = cache.metric(AppSpacing.rimInset, radius);
    final color = AppColors.mintDark.withValues(alpha: 0.85);
    for (var i = 0; i < rest.length; i++) {
      var len = rest[i];
      final phase = i * 0.7;
      len *= 1 + 0.18 * (math.sin(t * math.pi * 2 + phase) - math.sin(phase));
      if (sound > 0) {
        len *= 1 + 0.45 * sound;
      }
      _bar(canvas, metric, i * 8.0, len, 3, color, base: 3);
      if (i != 0) {
        _bar(canvas, metric, -i * 8.0, len, 3, color, base: 3);
      }
    }
  }

  void _babyLive(Canvas canvas, Size size, double t, double sound) {
    canvas.drawPath(
      cache.path(6, radius),
      Paint()
        ..color = AppColors.mintDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    const lengths = [
      12.0,
      8.8,
      6.5,
      9.9,
      11.0,
      7.0,
      5.3,
      10.2,
      7.3,
      5.4,
      7.3,
      7.5,
      5.0,
      4.0,
      5.5,
      4.1,
      3.3,
    ];
    final metric = cache.metric(6, radius);
    for (var i = 0; i < lengths.length; i++) {
      var len = lengths[i];
      final phase = i * 0.55;
      len *= 1 + 0.12 * (math.sin(t * math.pi * 2 + phase) - math.sin(phase));
      if (sound > 0) {
        len *= 1 + 0.25 * sound;
      }
      _bar(canvas, metric, i * 8.0, len, 3, AppColors.mintDark, base: 1);
      if (i != 0) {
        _bar(canvas, metric, -i * 8.0, len, 3, AppColors.mintDark, base: 1);
      }
    }
  }

  void _crying(Canvas canvas, Size size, double t, {required double stroke}) {
    canvas.drawPath(
      cache.path(9, math.max(8, radius - 3)),
      Paint()
        ..color = AppColors.amberDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.round,
    );
    final metric = cache.metric(AppSpacing.rimInset, radius);
    final frame = t == 0 ? 0 : ((t * 6).floor()) % 6;
    const pulse = [1.0, 0.8, 0.92, 0.72, 0.96, 0.84];
    var k = 0;
    while (true) {
      final u = 8.0 * k;
      if (u > 778) break;
      final shape =
          24 *
          math.pow(1 - u / 778, 0.75) *
          (0.74 + 0.17 * math.cos(1.25 * k) + 0.09 * math.cos(2.9 * k)) *
          (1 - 0.45 * math.exp(-math.pow((u - 179.6) / 34, 2)));
      final p = t == 0
          ? 1.0
          : pulse[(frame + k ~/ 4) % 6] *
                (1 - 0.14 * ((5 * k + 3 * frame) % 4) / 3);
      final len = (shape * p).clamp(1.0, 28.0);
      _bar(canvas, metric, u, len, 3, AppColors.amberDark, base: 6);
      if (k != 0) {
        _bar(canvas, metric, -u, len, 3, AppColors.amberDark, base: 6);
      }
      k++;
    }
  }

  void _reconnecting(Canvas canvas, Size size, double t) {
    final path = cache.path(9, math.max(8, radius - 3));
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.reconnectTrack
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    final metric = cache.metric(9, math.max(8, radius - 3));
    final top = metric.length / 2;
    _dash(
      canvas,
      metric,
      top + 118 + t * metric.length,
      120,
      AppColors.white,
      6,
    );
  }

  void _lost(
    Canvas canvas,
    Size size, {
    required double stroke,
    required double lineInset,
    required double gap,
  }) {
    final corner = lineInset >= 9
        ? math.max(8.0, radius - 3)
        : math.max(4.0, radius);
    final metric = cache.metric(lineInset, corner);
    _dash(
      canvas,
      metric,
      gap / 2,
      metric.length - gap,
      AppColors.redDark,
      stroke,
    );
  }

  void _gapped(
    Canvas canvas,
    Size size, {
    required Color color,
    required double stroke,
    required double gap,
  }) {
    final metric = cache.metric(6, radius);
    final top = metric.length / 2;
    _dash(canvas, metric, top + gap / 2, metric.length - gap, color, stroke);
  }

  void _crown(Canvas canvas, Size size) {
    final metric = cache.metric(6, radius);
    final top = metric.length / 2;
    const reach = 230.0;
    const step = 7.2;
    for (var d = 0.0; d <= reach; d += step) {
      final alpha = math.pow(1 - d / reach, 1.4).toDouble();
      final paint = AppColors.mintDark.withValues(alpha: alpha);
      _dash(canvas, metric, top + d, step, paint, 5, cap: StrokeCap.butt);
      if (d > 0) {
        _dash(canvas, metric, top - d, step, paint, 5, cap: StrokeCap.butt);
      }
    }
  }

  void _bar(
    Canvas canvas,
    ui.PathMetric metric,
    double offset,
    double length,
    double stroke,
    Color color, {
    required double base,
  }) {
    final pos = _wrap(metric, offset);
    final tan = metric.getTangentForOffset(pos);
    if (tan == null) return;
    final inward = Offset(-tan.vector.dy, tan.vector.dx);
    final start = tan.position + inward * (base - 1);
    final end = tan.position + inward * (base + length - 1.5);
    canvas.drawLine(
      start,
      end,
      Paint()
        ..color = color
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  void _dash(
    Canvas canvas,
    ui.PathMetric metric,
    double start,
    double length,
    Color color,
    double stroke, {
    StrokeCap cap = StrokeCap.round,
  }) {
    var remaining = length;
    var cursor = _wrap(metric, start);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = cap
      ..strokeJoin = StrokeJoin.round;
    while (remaining > 0.1) {
      final take = math.min(remaining, metric.length - cursor);
      canvas.drawPath(metric.extractPath(cursor, cursor + take), paint);
      remaining -= take;
      cursor = 0;
    }
  }

  double _wrap(ui.PathMetric metric, double offset) {
    final len = metric.length;
    var v = offset % len;
    if (v < 0) v += len;
    return v;
  }

  @override
  bool shouldRepaint(covariant EdgeRimPainter oldDelegate) {
    return oldDelegate.radius != radius ||
        oldDelegate.reduceMotion != reduceMotion ||
        oldDelegate.from != from ||
        oldDelegate.to != to;
  }

  @override
  bool? hitTest(Offset position) => false;
}
