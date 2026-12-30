import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../domain/night_ribbon.dart';

const double _designWidth = 308;
const double _firstSlot = 3.5;
const double _pitch = 3.65;
const double _axisLabelWidth = 56;

double _slotX(int age, double width, TextDirection direction) {
  final fromStart = (_firstSlot + _pitch * age) * width / _designWidth;
  return direction == TextDirection.rtl ? fromStart : width - fromStart;
}

String clockLabel(DateTime time) {
  final local = time.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.hour)}:${two(local.minute)}';
}

class LiveLogRibbon extends StatelessWidget {
  const LiveLogRibbon({super.key, required this.bars, required this.now});

  final List<RibbonBar?> bars;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    final axisHeight = MediaQuery.textScalerOf(context).scale(20);
    final labelWidth = MediaQuery.textScalerOf(context).scale(_axisLabelWidth);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CustomPaint(
                size: Size(width, 53),
                painter: _RibbonPainter(bars: bars, direction: direction),
              ),
              const SizedBox(height: 7),
              SizedBox(
                width: width,
                height: axisHeight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var age = 0; age < bars.length; age++)
                      if (_isHalfHour(age))
                        Positioned(
                          left: (_slotX(age, width, direction) - labelWidth / 2)
                              .clamp(0.0, width - labelWidth),
                          width: labelWidth,
                          child: Text(
                            clockLabel(_timeAt(age)),
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.ltr,
                            maxLines: 1,
                            style: AppTextStyles.axis(AppColors.white68),
                          ),
                        ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  DateTime _timeAt(int age) => now.subtract(Duration(minutes: age));

  bool _isHalfHour(int age) => _timeAt(age).toLocal().minute % 30 == 0;
}

class _RibbonPainter extends CustomPainter {
  const _RibbonPainter({required this.bars, required this.direction});

  final List<RibbonBar?> bars;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = size.height - 1;
    void line(int age, double height, double stroke, Color color) {
      final x = _slotX(age, size.width, direction);
      canvas.drawLine(
        Offset(x, baseline),
        Offset(x, baseline - height),
        Paint()
          ..color = color
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var age = 1; age < bars.length; age++) {
      final bar = bars[age];
      if (bar == null) continue;
      switch (bar.kind) {
        case RibbonKind.quiet:
          line(age, 4 + 8 * bar.peak, 2.2, AppColors.ribbonQuiet);
        case RibbonKind.movement:
          line(age, 22 + 10 * bar.peak, 2.5, AppColors.movement);
        case RibbonKind.cry:
          line(age, 40 + 8 * bar.peak, 2.5, AppColors.amberDark);
      }
    }
    line(0, 38, 3, AppColors.cream);
    canvas.drawCircle(
      Offset(_slotX(0, size.width, direction), baseline - 48),
      3.5,
      Paint()..color = AppColors.cream,
    );
  }

  @override
  bool shouldRepaint(covariant _RibbonPainter oldDelegate) =>
      oldDelegate.bars != bars || oldDelegate.direction != direction;
}
