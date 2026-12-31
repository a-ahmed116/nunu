import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/features/parent/domain/live_log.dart';
import 'package:nunu/features/parent/presentation/bloc/live_state.dart';
import 'package:nunu/features/parent/presentation/screens/live_view.dart';
import 'package:nunu/features/parent/presentation/widgets/live_controls.dart';
import 'package:nunu/features/parent/presentation/widgets/live_light_bar.dart';
import 'package:nunu/features/parent/presentation/widgets/live_lost_lines.dart';
import 'package:nunu/features/session/domain/torch_state.dart';


LiveState _lost(LiveOverlay overlay) => LiveState(
  status: LiveStatus.lost,
  timer: Duration.zero,
  battery: 78,
  batteryLow: false,
  soundOn: true,
  torch: TorchState.off,
  torchLevel: null,
  nightOn: true,
  controlsVisible: true,
  unseenEvents: false,
  log: const LiveLog(minutes: [], events: []),
  overlay: overlay,
  lastPictureTime: DateTime(2026),
  inWindow: false,
  ended: null,
  pictureShown: true,
);

Future<void> _pumpView(
  WidgetTester tester,
  LiveState state, {
  VoidCallback? onPictureTap,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LiveView(
        state: state,
        level: ValueNotifier(0),
        video: const SizedBox.expand(),
        onPictureTap: onPictureTap ?? () {},
        onSound: () {},
        onFlash: () {},
        onNight: () {},
        onSheet: () {},
        onClose: () {},
        onSheetClose: () {},
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  for (final size in const [Size(360, 640), Size(375, 667), Size(390, 844)]) {
    testWidgets('a lost link is named with no alarm $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      await _pumpView(
        tester,
        _lost(LiveOverlay.none),
        onPictureTap: () => taps++,
      );
      expect(find.text('Connection lost'), findsOneWidget);
      expect(find.text('Stop alarm'), findsNothing);
      expect(find.bySemanticsLabel('Sound'), findsOneWidget);
      await tester.tapAt(size.center(Offset.zero));
      expect(taps, 1);
    });
  }

  testWidgets('swipe up opens the night log', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LiveView(
          state: _lost(LiveOverlay.none).copyWith(status: LiveStatus.quiet),
          level: ValueNotifier(0),
          video: const SizedBox.expand(),
          onPictureTap: () {},
          onSound: () {},
          onFlash: () {},
          onNight: () {},
          onSheet: () => opened++,
          onClose: () {},
          onSheetClose: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.fling(find.byType(LiveView), const Offset(0, -240), 800);
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('no sound keeps the controls and shows no fault bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pumpView(
      tester,
      _lost(LiveOverlay.none).copyWith(status: LiveStatus.noSound),
    );
    expect(find.text('No sound'), findsOneWidget);
    expect(find.text('78%'), findsOneWidget);
    expect(find.byType(LiveControls), findsOneWidget);
    expect(find.byType(LiveLostLines), findsNothing);
  });

  testWidgets('light bar hides when torchLevel is null', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final quiet = _lost(LiveOverlay.none).copyWith(
      status: LiveStatus.quiet,
      torch: TorchState.on,
      torchLevel: null,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LiveView(
          state: quiet,
          level: ValueNotifier(0),
          video: const SizedBox.expand(),
          onPictureTap: () {},
          onSound: () {},
          onFlash: () {},
          onNight: () {},
          onSheet: () {},
          onClose: () {},
          onSheetClose: () {},
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(LiveLightBar), findsNothing);
  });

  testWidgets(
    'light bar drag sends at most once per 150 ms and the last value',
    (tester) async {
      final sent = <double>[];
      var now = DateTime.utc(2026);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Stack(
              children: [
                LiveLightBar(level: 0.1, now: () => now, onLevel: sent.add),
              ],
            ),
          ),
        ),
      );
      final bar = find.byType(LiveLightBar);
      final gesture = await tester.startGesture(tester.getCenter(bar));
      await gesture.moveBy(const Offset(20, 0));
      now = now.add(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(20, 0));
      now = now.add(const Duration(milliseconds: 40));
      await gesture.moveBy(const Offset(20, 0));
      expect(sent.length, lessThanOrEqualTo(2));
      now = now.add(const Duration(milliseconds: 150));
      await gesture.up();
      expect(sent, isNotEmpty);
      expect(sent.last, greaterThan(0.1));
    },
  );

  testWidgets('light bar is mirrored in Arabic', (tester) async {
    double? picked;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: Stack(
              children: [
                LiveLightBar(level: 0.1, onLevel: (level) => picked = level),
              ],
            ),
          ),
        ),
      ),
    );
    final track = tester.getRect(
      find.descendant(
        of: find.byType(LiveLightBar),
        matching: find.byType(GestureDetector),
      ),
    );
    await tester.tapAt(Offset(track.left + 1, track.center.dy));
    expect(picked, greaterThan(0.8));
  });

  testWidgets('light bar thumb stays after release', (tester) async {
    final level = ValueNotifier(0.1);
    addTearDown(level.dispose);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Stack(
            children: [
              ValueListenableBuilder<double>(
                valueListenable: level,
                builder: (context, value, _) =>
                    LiveLightBar(level: value, onLevel: (_) {}),
              ),
            ],
          ),
        ),
      ),
    );
    final bar = find.byType(LiveLightBar);
    final gesture = await tester.startGesture(tester.getCenter(bar));
    await gesture.moveBy(const Offset(40, 0));
    await gesture.up();
    await tester.pump();
    final held = tester.getSemantics(find.bySemanticsLabel('Flash strength')).value;
    level.value = 0.1;
    await tester.pump();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Flash strength')).value,
      held,
    );
    expect(held, isNot('10%'));
  });

  testWidgets('light bar thumb sits under the finger at both ends', (
    tester,
  ) async {
    final sent = <double>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Stack(
            children: [LiveLightBar(level: 0.4, onLevel: sent.add)],
          ),
        ),
      ),
    );
    final track = tester.getRect(
      find.descendant(
        of: find.byType(LiveLightBar),
        matching: find.byType(GestureDetector),
      ),
    );
    await tester.tapAt(Offset(track.left + 1, track.center.dy));
    expect(sent, hasLength(1));
    expect(sent.single, closeTo(0.05, 0.02));
    await tester.tapAt(Offset(track.right - 1, track.center.dy));
    expect(sent, hasLength(2));
    expect(sent.last, closeTo(1.0, 0.02));
  });
}
