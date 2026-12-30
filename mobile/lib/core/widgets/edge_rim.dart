import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/app_spacing.dart';
import 'edge_rim_geometry.dart';
import 'edge_rim_painter.dart';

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
  const EdgeRim({super.key, required this.state, this.soundLevel, this.radius});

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
  late EdgeRimState _to;
  Map<EdgeRimState, double> _from = {};
  late final ValueNotifier<double> _level;
  Ticker? _ease;
  Duration _lastEase = Duration.zero;
  double _targetLevel = 0;
  bool _visible = true;
  final _cache = EdgeRimGeometry();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _to = widget.state;
    _from = {widget.state: 1};
    _loop = AnimationController(
      vsync: this,
      duration: _safeDuration(_loopDuration(widget.state)),
    );
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1,
    )..addStatusListener(_onFadeStatus);
    _targetLevel = (widget.soundLevel?.value ?? 0).clamp(0.0, 1.0);
    _level = ValueNotifier(_targetLevel);
    widget.soundLevel?.addListener(_onLevel);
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
      _from = _opacities();
      _to = widget.state;
      _loop.duration = _safeDuration(_loopDuration(widget.state));
      if (_reduceMotion) {
        _from = {widget.state: 1};
        _fade.value = 1;
      } else {
        _fade.forward(from: 0);
      }
      _syncMotion();
      setState(() {});
    }
  }

  void _onFadeStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _from = {_to: 1};
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    _syncMotion();
    if (!_visible) {
      _stopEase();
    } else {
      _startEaseIfNeeded();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.soundLevel?.removeListener(_onLevel);
    _stopEase();
    _loop.dispose();
    _fade.dispose();
    _level.dispose();
    super.dispose();
  }

  bool get _reduceMotion => MediaQuery.disableAnimationsOf(context);

  Map<EdgeRimState, double> _opacities() {
    final t = _fade.value;
    if (t >= 1) return {_to: 1};
    final mixed = <EdgeRimState, double>{};
    for (final entry in _from.entries) {
      mixed[entry.key] = entry.value * (1 - t);
    }
    mixed[_to] = (mixed[_to] ?? 0) + t;
    mixed.removeWhere((_, value) => value <= 0);
    return mixed;
  }

  void _onLevel() {
    _targetLevel = (widget.soundLevel?.value ?? 0).clamp(0.0, 1.0);
    if (_reduceMotion || !_visible) {
      _level.value = _targetLevel;
      _stopEase();
      return;
    }
    _startEaseIfNeeded();
  }

  void _startEaseIfNeeded() {
    if ((_level.value - _targetLevel).abs() < 0.001) {
      _level.value = _targetLevel;
      _stopEase();
      return;
    }
    _ease ??= createTicker(_onEase);
    if (!_ease!.isActive) {
      _lastEase = Duration.zero;
      _ease!.start();
    }
  }

  void _stopEase() {
    _ease?.stop();
  }

  void _onEase(Duration elapsed) {
    if (!mounted) return;
    final dt = _lastEase == Duration.zero
        ? 0.016
        : (elapsed - _lastEase).inMicroseconds / 1e6;
    _lastEase = elapsed;
    final t = 1 - math.exp(-dt / 0.2);
    final next = _level.value + (_targetLevel - _level.value) * t;
    if ((next - _targetLevel).abs() < 0.001) {
      _level.value = _targetLevel;
      _stopEase();
      return;
    }
    _level.value = next;
  }

  void _syncMotion() {
    final run =
        _visible &&
        !_reduceMotion &&
        _loopDuration(widget.state) != Duration.zero;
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
    if (_pip(widget.state)) return 16;
    final top = MediaQuery.paddingOf(context).top;
    return top < 30 ? AppSpacing.rimRadiusFlat : AppSpacing.rimRadius;
  }

  bool _pip(EdgeRimState state) =>
      state == EdgeRimState.pipQuiet ||
      state == EdgeRimState.pipCrying ||
      state == EdgeRimState.pipLost;

  @override
  Widget build(BuildContext context) {
    final radius = _radius(context);
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: EdgeRimPainter(
              from: _from,
              to: _to,
              fade: _fade,
              loop: _loop,
              level: _level,
              radius: radius,
              reduceMotion: _reduceMotion,
              cache: _cache,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
