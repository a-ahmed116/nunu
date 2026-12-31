import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../session/domain/torch_state.dart';
import '../bloc/live_state.dart';

const lightSendEvery = Duration(milliseconds: 150);
const lightBarWidth = 318.0;
const lightHold = Duration(seconds: 1);

bool liveLightBarVisible(LiveState state) {
  return state.torch == TorchState.on &&
      state.torchLevel != null &&
      state.controlsVisible &&
      !liveFault(state.status) &&
      state.status != LiveStatus.reconnecting &&
      state.status != LiveStatus.videoPaused;
}

class LiveLightBar extends StatefulWidget {
  const LiveLightBar({
    super.key,
    required this.level,
    required this.onLevel,
    this.now,
  });

  final double level;
  final ValueChanged<double> onLevel;
  final DateTime Function()? now;

  @override
  State<LiveLightBar> createState() => _LiveLightBarState();
}

class _LiveLightBarState extends State<LiveLightBar> {
  double? _drag;
  double? _held;
  DateTime? _sentAt;
  Timer? _holdTimer;

  double get _level => _drag ?? _held ?? widget.level;

  DateTime _now() => widget.now?.call() ?? DateTime.now();

  @override
  void didUpdateWidget(LiveLightBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final held = _held;
    if (held != null && (widget.level - held).abs() <= 0.01) {
      _held = null;
      _holdTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _holdTimer?.cancel();
    super.dispose();
  }

  double _fromDx(double dx, double width, bool rtl) {
    final t = (dx / width).clamp(0.0, 1.0);
    final along = rtl ? 1 - t : t;
    return 0.05 + along * 0.95;
  }

  void _move(double level, {required bool force}) {
    setState(() => _drag = level);
    final now = _now();
    if (!force &&
        _sentAt != null &&
        now.difference(_sentAt!) < lightSendEvery) {
      return;
    }
    _sentAt = now;
    widget.onLevel(level);
  }

  void _hold(double level) {
    _held = level;
    _holdTimer?.cancel();
    _holdTimer = Timer(lightHold, () {
      if (!mounted) return;
      setState(() => _held = null);
    });
  }

  void _end() {
    final level = _drag;
    if (level != null) {
      widget.onLevel(level);
      _hold(level);
    }
    setState(() => _drag = null);
  }

  void _tap(double level) {
    widget.onLevel(level);
    _hold(level);
    setState(() => _drag = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final level = _level.clamp(0.05, 1.0);
    final percent = (level * 100).round();
    return Semantics(
      slider: true,
      label: l10n.flashStrength,
      value: '$percent%',
      increasedValue: '${((level + 0.1).clamp(0.05, 1.0) * 100).round()}%',
      decreasedValue: '${((level - 0.1).clamp(0.05, 1.0) * 100).round()}%',
      onIncrease: () => widget.onLevel((level + 0.1).clamp(0.05, 1.0)),
      onDecrease: () => widget.onLevel((level - 0.1).clamp(0.05, 1.0)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Container(
          width: lightBarWidth,
          height: 56,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          decoration: BoxDecoration(
            color: AppColors.panel,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Row(
            children: [
              const NunuIcon(NunuGlyph.flash, size: 22, color: AppColors.amber),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (details) {
                          _tap(_fromDx(details.localPosition.dx, width, rtl));
                        },
                        onHorizontalDragStart: (details) {
                          _move(
                            _fromDx(details.localPosition.dx, width, rtl),
                            force: true,
                          );
                        },
                        onHorizontalDragUpdate: (details) {
                          _move(
                            _fromDx(details.localPosition.dx, width, rtl),
                            force: false,
                          );
                        },
                        onHorizontalDragEnd: (_) => _end(),
                        onHorizontalDragCancel: _end,
                        child: CustomPaint(
                          painter: _LightPainter(level: level, rtl: rtl),
                          child: const SizedBox.expand(),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LightPainter extends CustomPainter {
  const _LightPainter({required this.level, required this.rtl});

  final double level;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final along = ((level - 0.05) / 0.95).clamp(0.0, 1.0);
    final thumb = size.width * (rtl ? 1 - along : along);
    final middle = size.height / 2;
    RRect bar(double from, double to) => RRect.fromLTRBR(
      from,
      middle - 5,
      to,
      middle + 5,
      const Radius.circular(5),
    );
    canvas.drawRRect(bar(0, size.width), Paint()..color = AppColors.sliderTrack);
    canvas.drawRRect(
      rtl ? bar(thumb, size.width) : bar(0, thumb),
      Paint()..color = AppColors.amber,
    );
    canvas.drawCircle(
      Offset(thumb, middle),
      13,
      Paint()..color = AppColors.cream,
    );
  }

  @override
  bool shouldRepaint(covariant _LightPainter oldDelegate) =>
      oldDelegate.level != level || oldDelegate.rtl != rtl;
}
