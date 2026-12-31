import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/features/parent/domain/live_log.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/live_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/live_event.dart';
import 'package:nunu/features/parent/presentation/bloc/live_state.dart';
import 'package:nunu/features/parent/presentation/screens/live_view.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/parent/presentation/widgets/live_light_bar.dart';
import 'package:nunu/features/session/domain/torch_state.dart';

import '../../../fake_clock.dart';
import '../../../parent_session_fake.dart';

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
  alarmOn: true,
  lastPictureTime: DateTime(2026),
  inWindow: false,
  ended: null,
  pictureShown: true,
);

void main() {
  for (final size in const [Size(360, 640), Size(375, 667), Size(390, 844)]) {
    testWidgets('stop alarm reachable $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var stopped = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LiveView(
            state: _lost(LiveOverlay.none),
            level: ValueNotifier(0),
            video: const SizedBox.expand(),
            onPictureTap: () {},
            onSound: () {},
            onFlash: () {},
            onNight: () {},
            onSheet: () {},
            onClose: () {},
            onStopAlarm: () => stopped++,
            onSheetClose: () {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Stop alarm'));
      expect(stopped, 1);
    });
  }

  testWidgets('stop alarm reachable with a sheet given', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var stopped = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: LiveView(
          state: _lost(LiveOverlay.sheet),
          level: ValueNotifier(0),
          video: const SizedBox.expand(),
          onPictureTap: () {},
          onSound: () {},
          onFlash: () {},
          onNight: () {},
          onSheet: () {},
          onClose: () {},
          onStopAlarm: () => stopped++,
          onSheetClose: () {},
          sheet: const SizedBox(height: 300),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Stop alarm'));
    expect(stopped, 1);
  });

  test('an alarm closes the night log and the end question', () async {
    final session = FakeParentSession();
    final bloc = LiveBloc(session: session, clock: FakeClock());
    session.push(phase: ParentPhase.live, link: LinkState.live);
    bloc.add(const LiveEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    bloc.add(const LiveEvent.sheetOpened());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(bloc.state.overlay, LiveOverlay.sheet);
    session.push(
      phase: ParentPhase.live,
      link: LinkState.lost,
      faults: const [FaultKind.lost],
      siren: true,
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(bloc.state.overlay, LiveOverlay.none);
    expect(bloc.state.alarmOn, isTrue);
    await bloc.close();

    final confirmSession = FakeParentSession();
    final confirmBloc = LiveBloc(session: confirmSession, clock: FakeClock());
    confirmSession.push(phase: ParentPhase.live, link: LinkState.live);
    confirmBloc.add(const LiveEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    confirmBloc.add(const LiveEvent.endPressed());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    confirmSession.push(
      phase: ParentPhase.live,
      link: LinkState.lost,
      faults: const [FaultKind.lost],
      siren: true,
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(confirmBloc.state.overlay, LiveOverlay.none);
    expect(confirmBloc.state.alarmOn, isTrue);
    await confirmBloc.close();
  });

  testWidgets('light bar hides when torchLevel is null', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final quiet = _lost(LiveOverlay.none).copyWith(
      status: LiveStatus.quiet,
      alarmOn: false,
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
          onStopAlarm: () {},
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
    final bar = tester.getRect(find.byType(LiveLightBar));
    await tester.tapAt(Offset(bar.center.dx - 110 + 18, bar.center.dy));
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
    final bar = tester.getRect(find.byType(LiveLightBar));
    await tester.tapAt(Offset(bar.center.dx - 110 + 18, bar.center.dy));
    expect(sent, hasLength(1));
    expect(sent.single, closeTo(0.05, 0.02));
    await tester.tapAt(Offset(bar.center.dx + 110 - 18, bar.center.dy));
    expect(sent, hasLength(2));
    expect(sent.last, closeTo(1.0, 0.02));
  });
}
