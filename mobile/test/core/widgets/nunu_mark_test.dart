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
      expect(markSize.height, 52);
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
          child: RepaintBoundary(
            key: const ValueKey('mark-reference-boundary'),
            child: ColoredBox(
              color: AppColors.ground(Brightness.dark),
              child: NunuMark(semanticLabel: 'Nunu'),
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
      final image = await boundary.toImage(pixelRatio: 410 / 52);
      final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
      final result = (image.width, image.height, bytes!.buffer.asUint8List());
      image.dispose();
      return result;
    });
    final referenceBytes = File('test/core/widgets/nunu_mark_reference.png')
        .readAsBytesSync();
    final referenceImage = await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(referenceBytes);
      final frame = await codec.getNextFrame();
      final bytes = await frame.image.toByteData(
        format: ImageByteFormat.rawRgba,
      );
      final width = frame.image.width;
      final height = frame.image.height;
      frame.image.dispose();
      codec.dispose();
      return (width, height, bytes!.buffer.asUint8List());
    });
    final commonWidth = rendered!.$1 < referenceImage!.$1
        ? rendered.$1
        : referenceImage.$1;
    final commonHeight = rendered.$2 < referenceImage.$2
        ? rendered.$2
        : referenceImage.$2;
    final differingPixels = List.generate(commonWidth * commonHeight, (index) {
      final x = index % commonWidth;
      final y = index ~/ commonWidth;
      final renderedOffset = (y * rendered.$1 + x) * 4;
      final referenceOffset = (y * referenceImage.$1 + x) * 4;
      return List.generate(3, (channel) {
        return (rendered.$3[renderedOffset + channel] -
                referenceImage.$3[referenceOffset + channel])
            .abs();
      }).any((difference) => difference > 40);
    }).where((different) => different).length;
    expect(differingPixels / (commonWidth * commonHeight), lessThan(0.015));
  });

  testWidgets('uses a light tile and no dark tile', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Center(child: NunuMark(semanticLabel: 'Nunu')),
      ),
    );

    final mark = find.byType(NunuMark);
    final tile = find.descendant(of: mark, matching: find.byType(Container));
    expect(tester.getSize(tile), const Size(56, 56));
    final decoration =
        tester.widget<Container>(tile).decoration! as BoxDecoration;
    expect(decoration.color, AppColors.ground(Brightness.dark));
    expect(decoration.borderRadius, BorderRadius.circular(16));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Center(child: NunuMark(semanticLabel: 'Nunu')),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(
        of: find.byType(NunuMark),
        matching: find.byType(Container),
      ),
      findsNothing,
    );
  });
}
