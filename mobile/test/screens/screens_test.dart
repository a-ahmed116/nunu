import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/theme/app_colors.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/always_dark.dart';
import 'package:nunu/core/widgets/edge_rim.dart';

const _rimPages = <String, EdgeRimState>{
  'RimQuiet': EdgeRimState.quiet,
  'RimCrying': EdgeRimState.crying,
  'RimReconnecting': EdgeRimState.reconnecting,
  'RimLost': EdgeRimState.lost,
  'RimWaiting': EdgeRimState.waiting,
  'RimFound': EdgeRimState.found,
  'RimAttention': EdgeRimState.attention,
  'RimSearching': EdgeRimState.searching,
  'RimBabyLive': EdgeRimState.babyLive,
  'RimDim': EdgeRimState.dim,
  'Live': EdgeRimState.quiet,
  'LiveCrying': EdgeRimState.crying,
  'BabyLive': EdgeRimState.babyLive,
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('ReadexPro')
      ..addFont(rootBundle.load('assets/fonts/ReadexPro-Variable.ttf'));
    await font.load();
    Directory('build/screens').createSync(recursive: true);
  });

  for (final entry in _rimPages.entries) {
    testWidgets('render ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 141, bottom: 102);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      final withFeed = entry.key == 'Live' ||
          entry.key == 'LiveCrying' ||
          entry.key == 'BabyLive';
      final key = GlobalKey();
      MemoryImage? feed;
      if (withFeed) {
        final bytes = File('../docs/mobile/design/assets/feed.png').readAsBytesSync();
        feed = MemoryImage(bytes);
      }
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            devicePixelRatio: 3,
            textScaler: TextScaler.linear(1),
            padding: EdgeInsets.only(top: 47, bottom: 34),
            disableAnimations: true,
          ),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark(),
            home: AlwaysDark(
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: withFeed ? AppColors.black : AppColors.groundDark,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (feed != null) Image(image: feed, fit: BoxFit.cover),
                      EdgeRim(state: entry.value),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      if (feed != null) {
        await tester.runAsync(() async {
          await precacheImage(feed!, tester.element(find.byType(EdgeRim)));
        });
      }
      await tester.pump();

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screens/${entry.key}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
