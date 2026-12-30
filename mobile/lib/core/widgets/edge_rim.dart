import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

enum EdgeRimState {
  quiet,
  crying,
  reconnecting,
  lost,
  waiting,
  found,
  attention,
  searching,
  babyLive,
  dim,
  pipQuiet,
  pipCrying,
  pipLost,
}

class EdgeRim extends StatefulWidget {
  const EdgeRim({
    super.key,
    required this.state,
    this.soundLevel,
    this.radius,
  });

  final EdgeRimState state;
  final ValueListenable<double>? soundLevel;
  final double? radius;

  @override
  State<EdgeRim> createState() => _EdgeRimState();
}

class _EdgeRimState extends State<EdgeRim>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _loop;
  late final AnimationController _fade;
  late EdgeRimState _from;
  late EdgeRimState _to;
  Ticker? _ease;
  Duration _lastEase = Duration.zero;
  double _level = 0;
  double _targetLevel = 0;
  bool _visible = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _from = widget.state;
    _to = widget.state;
    _loop = AnimationController(
      vsync: this,
      duration: _safeDuration(_loopDuration(widget.state)),
    );
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1,
    );
    widget.soundLevel?.addListener(_onLevel);
    _targetLevel = widget.soundLevel?.value ?? 0;
    _level = _targetLevel;
    _ease = createTicker(_onEase)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant EdgeRim oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.soundLevel != widget.soundLevel) {
      oldWidget.soundLevel?.removeListener(_onLevel);
      widget.soundLevel?.addListener(_onLevel);
      _onLevel();
    }
    if (oldWidget.state != widget.state) {
      _from = _to;
      _to = widget.state;
      _loop.duration = _safeDuration(_loopDuration(widget.state));
      if (_reduceMotion) {
        _fade.value = 1;
      } else {
        _fade.forward(from: 0);
      }
      _syncMotion();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.soundLevel?.removeListener(_onLevel);
    _ease?.dispose();
    _loop.dispose();
    _fade.dispose();
    super.dispose();
  }

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  void _onLevel() {
    _targetLevel = (widget.soundLevel?.value ?? 0).clamp(0.0, 1.0);
    if (_reduceMotion) {
      _level = _targetLevel;
    }
  }

  void _onEase(Duration elapsed) {
    if (!mounted) return;
    final dt = _lastEase == Duration.zero
        ? 0.016
        : (elapsed - _lastEase).inMicroseconds / 1e6;
    _lastEase = elapsed;
    if (_reduceMotion) {
      if (_level != _targetLevel) {
        setState(() => _level = _targetLevel);
      }
      return;
    }
    final t = 1 - math.exp(-dt / 0.2);
    final next = _level + (_targetLevel - _level) * t;
    if ((next - _level).abs() > 0.001) {
      setState(() => _level = next);
    }
  }

  void _syncMotion() {
    final run = _visible && !_reduceMotion && _loopDuration(widget.state) != Duration.zero;
    if (run) {
      if (!_loop.isAnimating) _loop.repeat();
    } else {
      _loop.stop();
      _loop.value = 0;
    }
  }

  Duration _safeDuration(Duration duration) =>
      duration == Duration.zero ? const Duration(milliseconds: 1) : duration;

  Duration _loopDuration(EdgeRimState state) {
    return switch (state) {
      EdgeRimState.quiet || EdgeRimState.babyLive => const Duration(seconds: 4),
      EdgeRimState.crying => const Duration(milliseconds: 1600),
      EdgeRimState.reconnecting => const Duration(milliseconds: 2400),
      EdgeRimState.waiting => const Duration(seconds: 6),
      _ => Duration.zero,
    };
  }

  double _radius(BuildContext context) {
    if (widget.radius != null) return widget.radius!;
    if (widget.state == EdgeRimState.pipQuiet ||
        widget.state == EdgeRimState.pipCrying ||
        widget.state == EdgeRimState.pipLost) {
      return 16;
    }
    final top = MediaQuery.paddingOf(context).top;
    return top < 30 ? AppSpacing.rimRadiusFlat : AppSpacing.rimRadius;
  }

  @override
  Widget build(BuildContext context) {
    final radius = _radius(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: Listenable.merge([_loop, _fade]),
          builder: (context, _) {
            return CustomPaint(
              painter: _EdgeRimPainter(
                from: _from,
                to: _to,
                fade: _fade.value,
                loop: _reduceMotion ? 0 : _loop.value,
                level: _level,
                radius: radius,
                pip: widget.state == EdgeRimState.pipQuiet ||
                    widget.state == EdgeRimState.pipCrying ||
                    widget.state == EdgeRimState.pipLost,
              ),
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
  }
}

class _EdgeRimPainter extends CustomPainter {
  _EdgeRimPainter({
    required this.from,
    required this.to,
    required this.fade,
    required this.loop,
    required this.level,
    required this.radius,
    required this.pip,
  });

  final EdgeRimState from;
  final EdgeRimState to;
  final double fade;
  final double loop;
  final double level;
  final double radius;
  final bool pip;

  @override
  void paint(Canvas canvas, Size size) {
    _lastSize = size;
    if (fade < 1 && from != to) {
      _paintState(canvas, size, from, 1 - fade, 0);
    }
    _paintState(canvas, size, to, from != to ? fade : 1, loop);
  }

  void _paintState(
    Canvas canvas,
    Size size,
    EdgeRimState state,
    double opacity,
    double t,
  ) {
    if (opacity <= 0) return;
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = AppColors.white.withValues(alpha: opacity),
    );
    switch (state) {
      case EdgeRimState.quiet:
        _quiet(canvas, size, t, bars: true, stroke: 3, inset: pip ? 3 : 7.5);
      case EdgeRimState.crying:
        _crying(canvas, size, t, stroke: pip ? 5 : 6);
      case EdgeRimState.reconnecting:
        _reconnecting(canvas, size, t);
      case EdgeRimState.lost:
        _lost(canvas, size, stroke: pip ? 5 : 6);
      case EdgeRimState.waiting:
        _plain(
          canvas,
          size,
          color: AppColors.creamWait,
          stroke: 2,
          opacity: _waitOpacity(t),
        );
      case EdgeRimState.found:
        _plain(canvas, size, color: AppColors.foundLine, stroke: 1.5);
        _crown(canvas, size);
      case EdgeRimState.attention:
        _gapped(
          canvas,
          size,
          color: AppColors.amberDark,
          stroke: 4,
          gap: 96,
          atTop: true,
        );
      case EdgeRimState.searching:
        _plain(canvas, size, color: AppColors.searchLine, stroke: 1.5);
      case EdgeRimState.babyLive:
        _babyLive(canvas, size, t);
      case EdgeRimState.dim:
        _plain(canvas, size, color: AppColors.dimRim, stroke: 1);
      case EdgeRimState.pipQuiet:
        _quiet(canvas, size, t, bars: false, stroke: 3, inset: 3);
      case EdgeRimState.pipCrying:
        _plain(
          canvas,
          size,
          color: AppColors.amberDark,
          stroke: 5,
          inset: 2.5,
        );
      case EdgeRimState.pipLost:
        _lost(canvas, size, stroke: 5, inset: 2.5, gap: 28);
    }
    canvas.restore();
  }

  double _waitOpacity(double t) {
    final wave = (math.sin(t * math.pi * 2 - math.pi / 2) + 1) / 2;
    return 0.4 + 0.6 * (1 - wave);
  }

  Path _rrectPath(Size size, double inset, double radius) {
    final r = math.min(radius, math.min(size.width, size.height) / 2 - inset);
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            inset,
            inset,
            size.width - inset * 2,
            size.height - inset * 2,
          ),
          Radius.circular(math.max(0, r)),
        ),
      );
  }

  void _plain(
    Canvas canvas,
    Size size, {
    required Color color,
    required double stroke,
    double opacity = 1,
    double? inset,
  }) {
    final lineInset = inset ?? (pip ? stroke / 2 : AppSpacing.rimInset);
    final paint = Paint()
      ..color = color.withValues(alpha: color.a * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final r = math.max(4.0, radius - math.max(0, lineInset - AppSpacing.rimInset));
    canvas.drawPath(_rrectPath(size, lineInset, r), paint);
  }

  void _quiet(
    Canvas canvas,
    Size size,
    double t, {
    required bool bars,
    required double stroke,
    required double inset,
  }) {
    final paint = Paint()
      ..color = AppColors.mintDark.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(_rrectPath(size, inset, radius - (inset - AppSpacing.rimInset)), paint);
    if (!bars) return;
    const rest = [6.0, 5.0, 5.6, 4.6, 5.4, 4.4, 4.8, 4.0];
    final phase = t * math.pi * 2;
    final metric = _rrectPath(size, inset, radius - (inset - AppSpacing.rimInset))
        .computeMetrics()
        .first;
    final origin = _bottomCenterOffset(metric);
    for (var i = 0; i < 8; i++) {
      final restLen = rest[i];
      final wobble = 0.18 * math.sin(phase + i * 0.7);
      final driven = restLen * (0.55 + 0.45 * level);
      final len = (driven + restLen * wobble).clamp(3.0, 10.0);
      _bar(canvas, metric, origin + i * 8, len, stroke, AppColors.mintDark.withValues(alpha: 0.85));
      if (i != 0) {
        _bar(canvas, metric, origin - i * 8, len, stroke, AppColors.mintDark.withValues(alpha: 0.85));
      }
    }
  }

  void _babyLive(Canvas canvas, Size size, double t) {
    const inset = 6.0;
    final paint = Paint()
      ..color = AppColors.mintDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(_rrectPath(size, inset, radius), paint);
    const lengths = [
      12.0, 8.8, 6.5, 9.9, 11.0, 7.0, 5.3, 10.2, 7.3, 5.4, 7.3, 7.5, 5.0, 4.0, 5.5, 4.1, 3.3,
    ];
    final metric = _rrectPath(size, inset, radius).computeMetrics().first;
    final origin = _bottomCenterOffset(metric);
    final phase = t * math.pi * 2;
    for (var i = 0; i < lengths.length; i++) {
      final wobble = 0.12 * math.sin(phase + i * 0.55);
      final len = (lengths[i] * (0.85 + 0.15 * level) + lengths[i] * wobble).clamp(3.0, 12.0);
      _bar(canvas, metric, origin + i * 8, len, 3, AppColors.mintDark);
      if (i != 0) {
        _bar(canvas, metric, origin - i * 8, len, 3, AppColors.mintDark);
      }
    }
  }

  void _crying(Canvas canvas, Size size, double t, {required double stroke}) {
    final inset = pip ? stroke / 2 : 9.0;
    final paint = Paint()
      ..color = AppColors.amberDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      _rrectPath(size, inset, math.max(8, radius - (inset - AppSpacing.rimInset))),
      paint,
    );
    if (pip) return;
    final metric = _rrectPath(size, inset, math.max(8, radius - 3)).computeMetrics().first;
    final origin = _bottomCenterOffset(metric);
    final frame = ((t * 6).floor()) % 6;
    const pulse = [1.0, 0.8, 0.92, 0.72, 0.96, 0.84];
    var k = 0;
    while (true) {
      final u = 8.0 * k;
      if (u > 778) break;
      final base = 24 *
          math.pow(1 - u / 778, 0.75) *
          (0.74 + 0.17 * math.cos(1.25 * k) + 0.09 * math.cos(2.9 * k)) *
          (1 - 0.45 * math.exp(-math.pow((u - 179.6) / 34, 2)));
      final p = pulse[(frame + k ~/ 4) % 6] * (1 - 0.14 * ((5 * k + 3 * frame) % 4) / 3);
      final len = (base * p).clamp(1.0, 28.0);
      _bar(canvas, metric, origin + u, len, 3, AppColors.amberDark, base: 6);
      if (k != 0) {
        _bar(canvas, metric, origin - u, len, 3, AppColors.amberDark, base: 6);
      }
      k++;
    }
  }

  void _reconnecting(Canvas canvas, Size size, double t) {
    const inset = 9.0;
    final path = _rrectPath(size, inset, math.max(8, radius - 3));
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.reconnectTrack
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6,
    );
    final metric = path.computeMetrics().first;
    final start = _topCenterOffset(metric) + 118 + t * metric.length;
    _dash(canvas, metric, start, 120, AppColors.white, 6);
  }

  void _lost(
    Canvas canvas,
    Size size, {
    required double stroke,
    double? inset,
    double gap = 96,
  }) {
    final lineInset = inset ?? 9.0;
    final path = _rrectPath(size, lineInset, math.max(8, radius - (lineInset - 6)));
    final metric = path.computeMetrics().first;
    final origin = _bottomCenterOffset(metric);
    _dash(
      canvas,
      metric,
      origin + gap / 2,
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
    required bool atTop,
  }) {
    const inset = 6.0;
    final path = _rrectPath(size, inset, radius);
    final metric = path.computeMetrics().first;
    final origin = atTop ? _topCenterOffset(metric) : _bottomCenterOffset(metric);
    _dash(canvas, metric, origin + gap / 2, metric.length - gap, color, stroke);
  }

  void _crown(Canvas canvas, Size size) {
    const inset = 6.0;
    final path = _rrectPath(size, inset, radius);
    final metric = path.computeMetrics().first;
    final origin = _topCenterOffset(metric);
    const reach = 230.0;
    const step = 7.2;
    for (var d = 0.0; d <= reach; d += step) {
      final alpha = math.pow(1 - d / reach, 1.4).toDouble();
      final paint = AppColors.mintDark.withValues(alpha: alpha);
      _dash(canvas, metric, origin + d, step, paint, 5, cap: StrokeCap.butt);
      if (d > 0) {
        _dash(canvas, metric, origin - d, step, paint, 5, cap: StrokeCap.butt);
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
    double base = 3,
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

  double _topCenterOffset(ui.PathMetric metric) {
    return _nearestOffset(metric, (size) => Offset(size.width / 2, 0), metric);
  }

  double _bottomCenterOffset(ui.PathMetric metric) {
    var best = 0.0;
    var bestDist = double.infinity;
    const samples = 240;
    for (var i = 0; i <= samples; i++) {
      final o = metric.length * i / samples;
      final tan = metric.getTangentForOffset(o);
      if (tan == null) continue;
      final score = (tan.position.dx - _lastSize.width / 2).abs() +
          (_lastSize.height - tan.position.dy);
      if (tan.position.dy > _lastSize.height * 0.7 && score < bestDist) {
        bestDist = score;
        best = o;
      }
    }
    return best;
  }

  Size _lastSize = Size.zero;

  double _nearestOffset(
    ui.PathMetric metric,
    Offset Function(Size size) target,
    ui.PathMetric _,
  ) {
    final goal = target(_lastSize);
    var best = 0.0;
    var bestDist = double.infinity;
    const samples = 240;
    for (var i = 0; i <= samples; i++) {
      final o = metric.length * i / samples;
      final tan = metric.getTangentForOffset(o);
      if (tan == null) continue;
      final d = (tan.position - goal).distance;
      if (d < bestDist) {
        bestDist = d;
        best = o;
      }
    }
    return best;
  }

  @override
  bool shouldRepaint(covariant _EdgeRimPainter oldDelegate) {
    return oldDelegate.from != from ||
        oldDelegate.to != to ||
        oldDelegate.fade != fade ||
        oldDelegate.loop != loop ||
        oldDelegate.level != level ||
        oldDelegate.radius != radius ||
        oldDelegate.pip != pip;
  }

  @override
  bool? hitTest(Offset position) => false;
}
