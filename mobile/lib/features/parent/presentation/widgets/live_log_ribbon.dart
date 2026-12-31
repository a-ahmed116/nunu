import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/design.dart';
import '../../domain/night_ribbon.dart';

const int _slots = 48;

class LiveLogRibbon extends StatelessWidget {
  const LiveLogRibbon({super.key, required this.bars});

  final List<RibbonBar?> bars;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size(double.infinity, 48),
        painter: _RibbonPainter(
          bars: bars,
          direction: Directionality.of(context),
        ),
      ),
    );
  }
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter({required this.bars, required this.direction});

  final List<RibbonBar?> bars;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final peaks = List<RibbonBar?>.filled(_slots, null);
    for (var age = 0; age < bars.length; age++) {
      final bar = bars[age];
      if (bar == null) continue;
      final slot = age * _slots ~/ bars.length;
      final held = peaks[slot];
      if (held == null || _height(bar) > _height(held)) peaks[slot] = bar;
    }
    final baseline = size.height - 2;
    for (var slot = 0; slot < _slots; slot++) {
      final along = 2 + (size.width - 4) * slot / (_slots - 1);
      final x = direction == TextDirection.rtl ? along : size.width - along;
      final bar = peaks[slot];
      canvas.drawLine(
        Offset(x, baseline),
        Offset(x, baseline - (bar == null ? 5 : _height(bar))),
        strokePaint(switch (bar?.kind) {
          RibbonKind.cry => AppColors.amber,
          RibbonKind.movement => AppColors.cream,
          _ => AppColors.ribbonQuiet,
        }, 4),
      );
    }
  }

  double _height(RibbonBar bar) => switch (bar.kind) {
    RibbonKind.quiet => 5 + 8 * bar.peak,
    RibbonKind.movement => 30,
    RibbonKind.cry => 44,
  };

  @override
  bool shouldRepaint(covariant _RibbonPainter oldDelegate) =>
      oldDelegate.bars != bars || oldDelegate.direction != direction;
}
