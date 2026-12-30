import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_colors.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/features/parent/domain/live_log.dart';
import 'package:nunu/features/parent/domain/night_ribbon.dart';
import 'package:nunu/features/parent/presentation/bloc/live_state.dart';
import 'package:nunu/core/widgets/end_sheet.dart';
import 'package:nunu/features/parent/presentation/widgets/live_log_sheet.dart';
import 'package:nunu/features/parent/presentation/widgets/live_pip_content.dart';
import 'package:nunu/features/session/domain/event_kind.dart';
import 'package:nunu/features/session/domain/night_event.dart';

const _quietPeaks = <double?>[
  null,
  0.075,
  0.35,
  0.3,
  0.65,
  1.0,
  0.487,
  0.463,
  0.2,
  0.075,
  0.237,
  0.4,
  0.287,
  0.55,
  0.95,
  0.688,
  0.263,
  0.2,
  0.088,
  0.225,
  0.45,
  0.412,
  0.737,
  0.838,
  0.5,
  0.15,
  0.05,
  0.263,
  0.475,
  0.35,
  0.688,
  0.987,
  0.438,
  0.375,
  0.125,
  0.062,
  0.4,
  0.5,
  0.312,
  0.562,
  null,
  null,
  0.188,
  0.062,
  0.275,
  0.312,
  0.525,
  0.438,
  0.725,
  0.763,
  0.412,
  0.088,
  0.05,
  0.438,
  0.6,
  0.388,
  0.7,
  null,
  null,
  0.275,
  0.037,
  0.213,
  0.55,
  0.575,
  0.338,
  0.55,
  0.812,
  0.475,
  0.112,
  0.075,
  0.45,
  0.388,
  0.575,
  0.438,
  0.688,
  null,
  null,
  0.025,
  0.162,
  0.588,
  0.688,
  0.412,
  0.688,
  0.838,
];

final _now = DateTime(2026, 1, 10, 21, 37, 30);

DateTime _at(int hour, int minute, [int second = 0]) =>
    DateTime(2026, 1, 10, hour, minute, second);

LiveLog _sampleLog() {
  const eventPeaks = {75: 0.0, 76: 0.8, 57: 0.0, 58: 1.0, 40: 0.2, 41: 1.0};
  return LiveLog(
    minutes: [
      for (var age = 0; age < ribbonMinutes; age++)
        if (eventPeaks[age] ?? _quietPeaks[age] case final peak?)
          NightMinute(
            minute: _at(21, 37).subtract(Duration(minutes: age)),
            peak: peak,
          ),
    ],
    events: [
      NightEvent(
        id: 1,
        kind: EventKind.move,
        at: _at(20, 21, 30),
        lengthMs: 40000,
      ),
      NightEvent(id: 2, kind: EventKind.cry, at: _at(20, 39), lengthMs: 120000),
      NightEvent(
        id: 3,
        kind: EventKind.move,
        at: _at(20, 56, 30),
        lengthMs: 40000,
      ),
    ],
  );
}

LiveLog _manyLog() => LiveLog(
  minutes: _sampleLog().minutes,
  events: [
    for (var i = 0; i < 200; i++)
      NightEvent(
        id: i,
        kind: EventKind.values[i % EventKind.values.length],
        at: _now.subtract(Duration(seconds: 25 * i)),
        lengthMs: i % 4 == 0 ? 65000 : 5000,
      ),
  ],
);

late final MemoryImage _feed;

Widget _logSheet({
  LiveLog? log,
  VoidCallback? onClose,
  VoidCallback? onSettings,
}) => LiveLogSheet(
  log: log ?? _sampleLog(),
  now: _now,
  onClose: onClose ?? () {},
  onSettings: onSettings ?? () {},
);

Widget _endSheet({VoidCallback? onConfirm, VoidCallback? onKeep}) =>
    EndSheet(
      body: 'Sound and picture will stop on this phone',
      onConfirm: onConfirm ?? () {},
      onKeep: onKeep ?? () {},
    );

Widget _overFeed(Widget sheet, {bool dim = false}) => Scaffold(
  body: Stack(
    fit: StackFit.expand,
    children: [
      Image(image: _feed, fit: BoxFit.cover),
      if (dim) ColoredBox(color: AppColors.black.withValues(alpha: 0.5)),
      Positioned(left: 0, right: 0, bottom: 0, child: sheet),
    ],
  ),
);

Widget _pip(LiveStatus status) => ClipRRect(
  borderRadius: BorderRadius.circular(16),
  child: LivePipContent(
    status: status,
    video: Stack(
      children: [
        Positioned(
          left: -45.9,
          top: -97.6,
          width: 223.8,
          height: 484.4,
          child: Image(image: _feed, fit: BoxFit.fill),
        ),
      ],
    ),
  ),
);

class _Page {
  const _Page(
    this.name,
    this.build, {
    this.locale = const Locale('ar'),
    this.size = const Size(390, 844),
    this.textScale = 1,
  });

  final String name;
  final Widget Function() build;
  final Locale locale;
  final Size size;
  final double textScale;
}

List<_Page> _variants(String name, Widget Function() build) => [
  _Page(name, build),
  _Page('$name-en', build, locale: const Locale('en')),
  _Page('$name-200', build, textScale: 2),
  _Page('$name-small', build, size: const Size(360, 640)),
];

final _pages = <_Page>[
  ..._variants('LiveSheet', () => _overFeed(_logSheet())),
  _Page(
    'LiveSheet-empty',
    () => _overFeed(
      _logSheet(
        log: const LiveLog(minutes: [], events: []),
      ),
    ),
  ),
  _Page('LiveSheet-many', () => _overFeed(_logSheet(log: _manyLog()))),
  _Page(
    'LiveSheet-many-small-200',
    () => _overFeed(_logSheet(log: _manyLog())),
    size: const Size(360, 640),
    textScale: 2,
  ),
  ..._variants('LiveEnd', () => _overFeed(_endSheet(), dim: true)),
  _Page(
    'LivePipParts',
    () => _pip(LiveStatus.quiet),
    size: const Size(132, 234),
  ),
  _Page(
    'LivePipCryingParts',
    () => _pip(LiveStatus.crying),
    size: const Size(132, 234),
  ),
  _Page(
    'LivePipLostParts',
    () => _pip(LiveStatus.lost),
    size: const Size(132, 234),
  ),
];

Widget _app(_Page page, {Key? boundary, Widget? home}) => MediaQuery(
  data: MediaQueryData(
    size: page.size,
    devicePixelRatio: 2,
    textScaler: TextScaler.linear(page.textScale),
    padding: const EdgeInsets.only(top: 47, bottom: 34),
    disableAnimations: true,
  ),
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: page.locale,
    theme: AppTheme.dark(),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: RepaintBoundary(key: boundary, child: home ?? page.build()),
  ),
);

void _useSurface(WidgetTester tester, Size size) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpSheet(WidgetTester tester, Widget sheet) async {
  _useSurface(tester, const Size(390, 844));
  await tester.pumpWidget(
    _app(
      _Page('behaviour', () => sheet),
      home: Scaffold(
        body: Align(alignment: Alignment.bottomCenter, child: sheet),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('ReadexPro')
      ..addFont(rootBundle.load('assets/fonts/ReadexPro-Variable.ttf'));
    await font.load();
    _feed = MemoryImage(
      File('../docs/mobile/design/assets/feed.png').readAsBytesSync(),
    );
    Directory('build/screens').createSync(recursive: true);
  });

  for (final page in _pages) {
    testWidgets('render ${page.name}', (tester) async {
      _useSurface(tester, page.size);
      final key = GlobalKey();
      await tester.pumpWidget(_app(page, boundary: key));
      await tester.runAsync(() => precacheImage(_feed, key.currentContext!));
      await tester.pump();
      await tester.pump();

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screens/${page.name}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }

  test('a two minute cry marks exactly its two minutes', () {
    final bars = ribbonBars(
      LiveLog(
        minutes: const [],
        events: [
          NightEvent(
            id: 1,
            kind: EventKind.cry,
            at: _at(20, 39),
            lengthMs: 120000,
          ),
        ],
      ),
      _now,
    );
    expect(
      [
        for (var age = 0; age < bars.length; age++)
          if (bars[age] != null) age,
      ],
      [57, 58],
    );
    expect(bars[57]!.kind, RibbonKind.cry);
  });

  test('data older than 84 minutes is ignored', () {
    final bars = ribbonBars(
      LiveLog(
        minutes: [
          NightMinute(minute: _at(20, 14), peak: 2),
          NightMinute(minute: _at(20, 13), peak: 0.5),
        ],
        events: [NightEvent(id: 1, kind: EventKind.move, at: _at(20, 13, 59))],
      ),
      _now,
    );
    expect(bars, hasLength(84));
    expect(bars.whereType<RibbonBar>(), hasLength(1));
    expect(bars[83]!.kind, RibbonKind.quiet);
    expect(bars[83]!.peak, 1);
  });

  test('a running cry reaches the current minute', () {
    final bars = ribbonBars(
      LiveLog(
        minutes: const [],
        events: [NightEvent(id: 1, kind: EventKind.cry, at: _at(21, 35))],
      ),
      _now,
    );
    expect(bars.whereType<RibbonBar>(), hasLength(3));
    expect(bars[0]!.kind, RibbonKind.cry);
  });

  testWidgets('settings row and handle call their callbacks', (tester) async {
    var closed = 0;
    var settings = 0;
    await _pumpSheet(
      tester,
      _logSheet(onClose: () => closed++, onSettings: () => settings++),
    );
    await tester.tap(find.text('الإعدادات'));
    expect((closed, settings), (0, 1));
    await tester.tap(find.bySemanticsLabel('إغلاق'));
    expect((closed, settings), (1, 1));
    await tester.drag(find.bySemanticsLabel('إغلاق'), const Offset(0, 80));
    expect((closed, settings), (2, 1));
    await tester.drag(find.bySemanticsLabel('إغلاق'), const Offset(0, -80));
    expect((closed, settings), (2, 1));
  });

  testWidgets('end buttons call their own callbacks', (tester) async {
    var ended = 0;
    var kept = 0;
    await _pumpSheet(
      tester,
      _endSheet(onConfirm: () => ended++, onKeep: () => kept++),
    );
    await tester.tap(find.text('إنهاء'));
    expect((ended, kept), (1, 0));
    await tester.tap(find.text('متابعة المراقبة'));
    expect((ended, kept), (1, 1));
  });

  testWidgets('a running cry shows no duration', (tester) async {
    await _pumpSheet(
      tester,
      _logSheet(
        log: LiveLog(
          minutes: const [],
          events: [NightEvent(id: 1, kind: EventKind.cry, at: _at(21, 30))],
        ),
      ),
    );
    expect(find.text('بكاء'), findsOneWidget);
    expect(find.textContaining('دقيق'), findsNothing);
  });
}
