import 'package:flutter/material.dart';

/// Approximates CSS `text-wrap: balance` with the same line count as [maxWidth].
class BalancedText extends StatelessWidget {
  const BalancedText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
  });

  final String text;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        // Keep Wi-Fi together, matching the design nowrap span.
        final shown = text.replaceAll('Wi-Fi', 'Wi-\u2060Fi');
        if (!maxWidth.isFinite || maxWidth <= 0) {
          return Text(shown, style: style, textAlign: textAlign);
        }
        final direction = Directionality.of(context);
        final scaler = MediaQuery.textScalerOf(context);
        final locale = Localizations.localeOf(context);
        final defaults = DefaultTextStyle.of(context);
        final effective = defaults.style.merge(style);

        TextPainter painterFor(String value, double width) {
          return TextPainter(
            text: TextSpan(text: value, style: effective),
            textAlign: textAlign,
            textDirection: direction,
            textScaler: scaler,
            locale: locale,
            textHeightBehavior: defaults.textHeightBehavior,
            textWidthBasis: defaults.textWidthBasis,
          )..layout(maxWidth: width);
        }

        double measure(String value) =>
            painterFor(value, double.infinity).width;

        final lineCount =
            painterFor(shown, maxWidth).computeLineMetrics().length;
        var display = shown;
        if (lineCount > 1 && lineCount <= 6) {
          display = _balancedLines(
                shown: shown,
                lineCount: lineCount,
                maxWidth: maxWidth,
                measure: measure,
              ) ??
              shown;
        }
        return Text(
          display,
          style: effective,
          textAlign: textAlign,
          textHeightBehavior: defaults.textHeightBehavior,
          textWidthBasis: defaults.textWidthBasis,
        );
      },
    );
  }

  static String? _balancedLines({
    required String shown,
    required int lineCount,
    required double maxWidth,
    required double Function(String) measure,
  }) {
    final words = shown.split(' ').where((word) => word.isNotEmpty).toList();
    if (words.length < lineCount) return null;
    final space = measure('x x') - measure('xx');
    double lineWidth(int start, int end) {
      var width = 0.0;
      for (var i = start; i <= end; i++) {
        if (i > start) width += space;
        width += measure(words[i]);
      }
      return width;
    }

    List<String>? solve({required bool avoidWifiBreak}) {
      final n = words.length;
      final best = List<double>.filled(n + 1, double.infinity);
      final prev = List<int>.filled(n + 1, -1);
      final used = List<int>.filled(n + 1, 0);
      best[0] = 0;
      final linePenalty = maxWidth * 15 * 4;
      for (var end = 1; end <= n; end++) {
        for (var start = 0; start < end; start++) {
          if (!best[start].isFinite) continue;
          if (avoidWifiBreak &&
              start > 0 &&
              words[start - 1].replaceAll('\u2060', '') == 'Wi-Fi') {
            continue;
          }
          final width = lineWidth(start, end - 1);
          if (width > maxWidth + 0.5 && end - start > 1) continue;
          final delta = maxWidth - width;
          final widthScore = delta < 0 ? 1e12 : delta * delta;
          final orphan = end == n && start == n - 1 ? 10000.0 : 0.0;
          final score = best[start] + widthScore + orphan + linePenalty;
          if (score < best[end]) {
            best[end] = score;
            prev[end] = start;
            used[end] = used[start] + 1;
          }
        }
      }
      if (!best[n].isFinite || used[n] != lineCount) return null;
      final parts = <String>[];
      var end = n;
      while (end > 0) {
        final start = prev[end];
        parts.add(words.sublist(start, end).join(' '));
        end = start;
      }
      return parts.reversed.toList();
    }

    var lines = solve(avoidWifiBreak: false);
    if (lines != null &&
        lines.any((line) => line.replaceAll('\u2060', '').endsWith('Wi-Fi'))) {
      lines = solve(avoidWifiBreak: true) ?? lines;
    }
    if (lines == null) return null;
    // A balanced line can be wider than the narrow greedy width, but never
    // wider than the box. Fall back if a chosen line does not fit.
    for (final line in lines) {
      if (measure(line) > maxWidth + 1) return null;
    }
    return lines.join('\n');
  }
}
