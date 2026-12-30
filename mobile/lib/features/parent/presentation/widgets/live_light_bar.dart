import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../session/domain/torch_state.dart';
import '../bloc/live_state.dart';
import '../screens/live_chrome.dart';

const lightSendEvery = Duration(milliseconds: 150);

bool liveLightBarVisible(LiveState state) {
  return state.torch == TorchState.on &&
      state.torchLevel != null &&
      state.controlsVisible &&
      !liveFault(state.status) &&
      state.status != LiveStatus.reconnecting &&
      state.status != LiveStatus.videoPaused &&
      !state.alarmOn;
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
  DateTime? _sentAt;

  double get _level => _drag ?? widget.level;

  DateTime _now() => widget.now?.call() ?? DateTime.now();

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

  void _end() {
    final level = _drag;
    if (level != null) widget.onLevel(level);
    setState(() => _drag = null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final bottom = liveBottomPad(context) + 78 + 12;
    final level = _level.clamp(0.05, 1.0);
    return Positioned(
      left: 0,
      right: 0,
      bottom: bottom,
      child: Center(
        child: Semantics(
          slider: true,
          label: l10n.flashStrength,
          value: level.toStringAsFixed(2),
          increasedValue: (level + 0.1).clamp(0.05, 1.0).toStringAsFixed(2),
          decreasedValue: (level - 0.1).clamp(0.05, 1.0).toStringAsFixed(2),
          onIncrease: () => widget.onLevel((level + 0.1).clamp(0.05, 1.0)),
          onDecrease: () => widget.onLevel((level - 0.1).clamp(0.05, 1.0)),
          child: SizedBox(
            width: 220,
            height: 48,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) {
                    _move(
                      _fromDx(details.localPosition.dx, width, rtl),
                      force: true,
                    );
                    _end();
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
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 2),
                        child: LiveLightIcons(),
                      ),
                      CustomPaint(
                        painter: _LightPainter(level: level, rtl: rtl),
                        child: const SizedBox.expand(),
                      ),
                    ],
                  ),
                );
              },
            ),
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
    final thumbX = rtl ? size.width * (1 - along) : size.width * along;
    final track = RRect.fromLTRBR(
      18,
      size.height / 2 - 3,
      size.width - 18,
      size.height / 2 + 3,
      const Radius.circular(3),
    );
    canvas.drawRRect(
      track,
      Paint()..color = AppColors.cream.withValues(alpha: 0.35),
    );
    canvas.drawCircle(
      Offset(thumbX.clamp(18, size.width - 18), size.height / 2),
      12,
      Paint()..color = AppColors.cream,
    );
  }

  @override
  bool shouldRepaint(covariant _LightPainter oldDelegate) =>
      oldDelegate.level != level || oldDelegate.rtl != rtl;
}

class LiveLightIcons extends StatelessWidget {
  const LiveLightIcons({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Opacity(
          opacity: 0.45,
          child: NunuIcon(NunuGlyph.flash, size: 16, color: AppColors.cream),
        ),
        NunuIcon(NunuGlyph.flash, size: 16, color: AppColors.cream),
      ],
    );
  }
}
