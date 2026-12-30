import 'dart:typed_data';
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/nunu_mark.dart';

void main() {
  testWidgets('has its localized image label and fixed mark proportions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    Future<Uint8List> render(Locale locale) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: locale,
          theme: AppTheme.dark(),
          home: Center(
            child: RepaintBoundary(
              key: const ValueKey('mark-boundary'),
              child: NunuMark(
                height: 28,
                semanticLabel: locale.languageCode == 'ar' ? 'نونو' : 'Nunu',
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final label = locale.languageCode == 'ar' ? 'نونو' : 'Nunu';
      expect(find.bySemanticsLabel(label), findsOneWidget);
      final markSize = tester.getSize(
        find.descendant(
          of: find.byType(NunuMark),
          matching: find.byType(CustomPaint),
        ),
      );
      expect(markSize.width / markSize.height, closeTo(670 / 410, 0.000001));

      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('mark-boundary')),
      );
      return (await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
        image.dispose();
        return bytes!.buffer.asUint8List();
      }))!;
    }

    final english = await render(const Locale('en'));
    final arabic = await render(const Locale('ar'));
    expect(arabic, orderedEquals(english));
    semantics.dispose();
  });
}
