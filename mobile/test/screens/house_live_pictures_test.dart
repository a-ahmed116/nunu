import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_colors.dart';
import 'package:nunu/core/theme/app_text_styles.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/end_sheet.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_state.dart';
import 'package:nunu/features/baby/presentation/screens/baby_dim_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_live_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_waiting_view.dart';
import 'package:nunu/features/parent/domain/live_log.dart';
import 'package:nunu/features/parent/domain/night_ribbon.dart';
import 'package:nunu/features/parent/presentation/bloc/live_state.dart';
import 'package:nunu/features/parent/presentation/screens/live_view.dart';
import 'package:nunu/features/parent/presentation/widgets/live_log_sheet.dart';
import 'package:nunu/features/parent/presentation/widgets/live_pip_content.dart';
import 'package:nunu/features/session/domain/event_kind.dart';
import 'package:nunu/features/session/domain/night_event.dart';
import 'package:nunu/features/session/domain/torch_state.dart';

const _quietPeaks = <double>[
  0.000, 0.000, 0.875, 0.875, 0.625, 0.625, 0.375, 0.125,
  0.125, 1.000, 1.000, 0.750, 0.750, 0.500, 0.250, 0.250,
  0.000, 0.000, 0.875, 0.875, 0.625, 0.375, 0.375, 0.125,
  0.125, 1.000, 1.000, 0.750, 0.500, 0.500, 0.250, 0.250,
  0.000, 0.000, 0.875, 0.625, 0.625, 0.375, 0.375, 0.125,
  0.125, 1.000, 0.750, 0.750, 0.500, 0.500, 0.250, 0.250,
  0.000, 0.875, 0.875, 0.625, 0.625, 0.375, 0.375, 0.125,
  1.000, 1.000, 0.750, 0.750, 0.500, 0.500, 0.250, 0.000,
  0.000, 0.875, 0.875, 0.625, 0.625, 0.375, 0.125, 0.125,
  1.000, 1.000, 0.750, 0.750, 0.500, 0.250, 0.250, 0.000,
  0.000, 0.875, 0.875, 0.625,
];

final _now = DateTime(2026, 1, 10, 21, 37, 30);

DateTime _at(int hour, int minute, [int second = 0]) =>
    DateTime(2026, 1, 10, hour, minute, second);

LiveLog _sampleLog() {
  return LiveLog(
    minutes: [
      for (var age = 0; age < ribbonMinutes; age++)
        NightMinute(
          minute: _at(21, 37).subtract(Duration(minutes: age)),
          peak: _quietPeaks[age],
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

LiveState _live({
  LiveStatus status = LiveStatus.quiet,
  bool controlsVisible = true,
  bool soundOn = true,
  bool nightOn = true,
  TorchState torch = TorchState.off,
  double? torchLevel,
  LiveOverlay overlay = LiveOverlay.none,
  LiveLog? log,
  DateTime? lastPictureTime,
  double? battery = 78,
}) {
  return LiveState(
    status: status,
    timer: const Duration(hours: 1, minutes: 24, seconds: 7),
    battery: battery,
    batteryLow: false,
    soundOn: soundOn,
    torch: torch,
    torchLevel: torchLevel,
    nightOn: nightOn,
    controlsVisible: controlsVisible,
    unseenEvents: false,
    log: log ?? const LiveLog(minutes: [], events: []),
    overlay: overlay,
    lastPictureTime: lastPictureTime,
    inWindow: false,
    ended: null,
    pictureShown: true,
  );
}

const _babyLive = BabyState(
  phase: BabyPhase.live,
  watcherCount: 2,
  timer: Duration(hours: 1, minutes: 24, seconds: 7),
  glow: false,
);

const _babyDim = BabyState(
  phase: BabyPhase.dim,
  watcherCount: 2,
  timer: Duration(hours: 1, minutes: 24, seconds: 7),
  glow: false,
);

late final MemoryImage _feed;

Widget _video() => Image(image: _feed, fit: BoxFit.cover);

Widget _liveView(
  LiveState state, {
  double level = 1,
  Widget? sheet,
}) {
  return LiveView(
    state: state,
    level: ValueNotifier(level),
    video: _video(),
    onPictureTap: () {},
    onSound: () {},
    onFlash: () {},
    onFlashLevel: (_) {},
    onNight: () {},
    onSheet: () {},
    onClose: () {},
    onSheetClose: () {},
    sheet: sheet,
  );
}

Widget _pipPage() {
  return Material(
    color: const Color(0xFFEDF0F4),
    child: Stack(
      children: [
        Positioned(
          left: 24,
          top: 400,
          width: 342,
          child: Text(
            'فوق أي تطبيق آخر',
            textAlign: TextAlign.center,
            style: AppTextStyles.heading(AppColors.ink, 22, height: 1.3),
          ),
        ),
        Positioned(
          left: 24,
          top: 470,
          width: 158,
          height: 281,
          child: LivePipContent(status: LiveStatus.quiet, video: _video()),
        ),
        Positioned(
          left: 208,
          top: 470,
          width: 158,
          height: 281,
          child: LivePipContent(status: LiveStatus.crying, video: _video()),
        ),
      ],
    ),
  );
}

class _Shot {
  const _Shot(
    this.name,
    this.build, {
    this.locale = const Locale('ar'),
    this.size = const Size(390, 844),
  });

  final String name;
  final Widget Function() build;
  final Locale locale;
  final Size size;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final readex = FontLoader('ReadexPro')
      ..addFont(rootBundle.load('assets/fonts/ReadexPro-Variable.ttf'));
    await readex.load();
    final baloo = FontLoader('BalooBhaijaan2')
      ..addFont(rootBundle.load('assets/fonts/BalooBhaijaan2-Variable.ttf'));
    await baloo.load();
    _feed = MemoryImage(
      File('../docs/mobile/design/house-and-moon/html/feed.jpg')
          .readAsBytesSync(),
    );
    Directory('build/house').createSync(recursive: true);
  });

  final shots = <_Shot>[
    _Shot('Live', () => _liveView(_live())),
    _Shot(
      'LiveCrying',
      () => _liveView(_live(status: LiveStatus.crying)),
    ),
    _Shot(
      'LiveCleanCrying',
      () => _liveView(
        _live(status: LiveStatus.crying, controlsVisible: false),
      ),
    ),
    _Shot(
      'LiveFlash',
      () => _liveView(
        _live(torch: TorchState.on, torchLevel: 0.43),
      ),
    ),
    _Shot('LiveNoSound', () => _liveView(_live(status: LiveStatus.noSound))),
    _Shot(
      'LiveReconnecting',
      () => _liveView(_live(status: LiveStatus.reconnecting)),
    ),
    _Shot(
      'LiveLost',
      () => _liveView(
        _live(
          status: LiveStatus.lost,
          lastPictureTime: _at(21, 38),
        ),
      ),
    ),
    _Shot(
      'LiveSheet',
      () => _liveView(
        _live(overlay: LiveOverlay.sheet, log: _sampleLog()),
        sheet: LiveLogSheet(
          log: _sampleLog(),
          now: _now,
          onClose: () {},
          onSettings: () {},
        ),
      ),
    ),
    _Shot(
      'LiveEnd',
      () => _liveView(
        _live(overlay: LiveOverlay.confirm),
        sheet: EndSheet(body: 'سيتوقف الصوت والصورة على هذا الهاتف', onConfirm: () {}, onKeep: () {}),
      ),
    ),
    _Shot('LivePip', _pipPage),
    _Shot(
      'BabyWaiting',
      () => BabyWaitingView(onBack: () {}, onQr: () {}, preview: _video()),
    ),
    _Shot(
      'BabyLive',
      () => BabyLiveView(
        state: _babyLive,
        preview: _video(),
        onEnd: () {},
        onTap: () {},
      ),
    ),
    _Shot(
      'BabyDim',
      () => BabyDimView(state: _babyDim, onShowCamera: () {}),
    ),
    _Shot(
      'LiveEnglish',
      () => _liveView(_live()),
      locale: const Locale('en'),
    ),
    _Shot(
      'LiveClean',
      () => _liveView(_live(controlsVisible: false)),
    ),
    _Shot(
      'LiveVideoPaused',
      () => _liveView(_live(status: LiveStatus.videoPaused)),
    ),
    _Shot(
      'LiveCameraStopped',
      () => _liveView(
        _live(
          status: LiveStatus.cameraStopped,
          lastPictureTime: _at(21, 38),
        ),
      ),
    ),
    _Shot(
      'LiveSheetEmpty',
      () => _liveView(
        _live(overlay: LiveOverlay.sheet),
        sheet: LiveLogSheet(
          log: const LiveLog(minutes: [], events: []),
          now: _now,
          onClose: () {},
          onSettings: () {},
        ),
      ),
    ),
    _Shot('LiveSmall', () => _liveView(_live()), size: const Size(320, 568)),
    _Shot(
      'BabyLiveSmall',
      () => BabyLiveView(
        state: _babyLive,
        preview: _video(),
        onEnd: () {},
        onTap: () {},
      ),
      size: const Size(320, 568),
    ),
    _Shot(
      'BabyWaitingSmall',
      () => BabyWaitingView(onBack: () {}, onQr: () {}, preview: _video()),
      size: const Size(320, 568),
    ),
  ];

  for (final shot in shots) {
    testWidgets('render ${shot.name}', (tester) async {
      const dpr = 2.0;
      final size = shot.size;
      tester.view.physicalSize = Size(size.width * dpr, size.height * dpr);
      tester.view.devicePixelRatio = dpr;
      tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      final key = GlobalKey();
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            devicePixelRatio: dpr,
            padding: const EdgeInsets.only(top: 47, bottom: 34),
            disableAnimations: true,
          ),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: shot.locale,
            theme: AppTheme.dark(),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(key: key, child: shot.build()),
          ),
        ),
      );
      await tester.runAsync(() async {
        await precacheImage(_feed, key.currentContext!);
      });
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: dpr);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/house/${shot.name}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }
}
