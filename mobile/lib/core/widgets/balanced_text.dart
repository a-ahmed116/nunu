import 'package:flutter/material.dart';

class BalancedText extends StatelessWidget {
  const BalancedText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
    this.textDirection,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final defaults = DefaultTextStyle.of(context);
        final effective = defaults.style.merge(style);
        if (!maxWidth.isFinite || maxWidth <= 0) {
          return Text(
            text,
            style: effective,
            textAlign: textAlign,
            textDirection: textDirection,
          );
        }
        final painter = TextPainter(
          text: TextSpan(text: text, style: effective),
          textAlign: textAlign,
          textDirection: textDirection ?? Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.localeOf(context),
          textHeightBehavior: defaults.textHeightBehavior,
          textWidthBasis: defaults.textWidthBasis,
        )..layout(maxWidth: maxWidth);
        final lines = painter.computeLineMetrics().length;
        var width = maxWidth;
        if (lines > 1) {
          var low = 0.0;
          var high = maxWidth;
          for (var i = 0; i < 10; i++) {
            final mid = (low + high) / 2;
            painter.layout(maxWidth: mid);
            if (painter.computeLineMetrics().length <= lines) {
              high = mid;
            } else {
              low = mid;
            }
          }
          width = high;
        }
        return Align(
          alignment: textAlign == TextAlign.center
              ? Alignment.center
              : AlignmentDirectional.centerStart,
          child: SizedBox(
            width: width,
            child: Text(
              text,
              style: effective,
              textAlign: textAlign,
              textDirection: textDirection,
              textHeightBehavior: defaults.textHeightBehavior,
              textWidthBasis: defaults.textWidthBasis,
            ),
          ),
        );
      },
    );
  }
}
