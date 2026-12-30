import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show ImageByteFormat;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/theme/app_colors.dart';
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
      expect(markSize.width / markSize.height, closeTo(634 / 604, 0.000001));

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

  testWidgets('matches the rendered SVG with the correct arc flags', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Center(
          child: ColoredBox(
            color: AppColors.ground(Brightness.dark),
            child: RepaintBoundary(
              key: const ValueKey('mark-reference-boundary'),
              child: NunuMark(height: 410, semanticLabel: 'Nunu'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('mark-reference-boundary')),
    );
    final rendered = await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
      image.dispose();
      return bytes!.buffer.asUint8List();
    });
    final referenceBytes = await File(
      'test/core/widgets/nunu_mark_reference.png',
    ).readAsBytes();
    final referenceImage = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(referenceBytes);
      final frame = await codec.getNextFrame();
      final bytes = await frame.image.toByteData(
        format: ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      codec.dispose();
      return bytes!.buffer.asUint8List();
    });
    final differingPixels = List.generate(410 * 431, (index) {
      final offset = index * 4;
      return List.generate(3, (channel) {
        return (rendered![offset + channel] - referenceImage![offset + channel])
            .abs();
      }).any((difference) => difference > 40);
    }).where((different) => different).length;
    expect(differingPixels / (410 * 431), lessThan(0.015));
  });
}
