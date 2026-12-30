import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/nunu_icons.dart';
import 'package:nunu/core/widgets/round_icon_button.dart';

void main() {
  testWidgets('tap 1 pt inside the 48 area of a 44 button fires once', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Center(
            child: RoundIconButton(
              glyph: NunuGlyph.close,
              semanticLabel: 'Close',
              size: 44,
              style: RoundIconStyle.close,
              onPressed: () => taps++,
            ),
          ),
        ),
      ),
    );

    final box = tester.getRect(find.byType(RoundIconButton));
    expect(box.width, 48);
    expect(box.height, 48);
    await tester.tapAt(Offset(box.left + 1, box.center.dy));
    await tester.pump();
    expect(taps, 1);
  });
}
