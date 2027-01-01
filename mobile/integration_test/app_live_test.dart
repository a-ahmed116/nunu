import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/app.dart';
import 'package:nunu/core/diagnostics/diagnostics_log.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/core/widgets/video_surface.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/data/webrtc_baby_capture.dart';
import 'package:nunu/features/baby/domain/baby_session_repository.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/baby/presentation/screens/baby_live_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_waiting_view.dart';
import 'package:nunu/features/parent/data/parent_alerts.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/widgets/live_light_bar.dart';
import 'package:nunu/features/parent/presentation/screens/live_page.dart';
import 'package:nunu/features/parent/presentation/screens/live_view.dart';
import 'package:nunu/core/widgets/end_sheet.dart';
import 'package:nunu/features/parent/presentation/widgets/live_log_sheet.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/data/discovery_repository_impl.dart';
import 'package:nunu/features/session/data/lan_discovery.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/data/webrtc_peer_media.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/torch_state.dart';
import 'package:nunu/features/settings/presentation/screens/settings_view.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:permission_handler/permission_handler.dart';

import 'loop_support.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'parent live page with a real baby picture',
    (tester) async {
      await Permission.camera.request();
      await Permission.microphone.request();
      await Permission.notification.request();

      await configureDependencies();
      await tester.pumpWidget(const NunuApp());
      await tester.pump();

      final addresses = await localLanAddresses();
      expect(addresses, isNotEmpty, reason: 'no private address: $addresses');
      expect(addresses.any((address) => address.startsWith('127.')), isFalse);

      SessionServer? babyServer;
      final babyMedia = <WebrtcPeerMedia>[];
      final babyCapture = WebrtcBabyCapture(MethodChannelNunuNative());
      final baby = BabySessionRepositoryImpl(
        clock: getIt<Clock>(),
        native: MethodChannelNunuNative(),
        discovery: DiscoveryRepositoryImpl(),
        capture: babyCapture,
        mediaFactory: ({localStream}) {
          final media = WebrtcPeerMedia(
            localStream: localStream,
            clock: getIt<Clock>(),
          );
          babyMedia.add(media);
          return media;
        },
        cryPlatform: Platform.isIOS ? CryPlatform.ios : CryPlatform.android,
        serverFactory: (name) {
          final created = SessionServer(deviceName: name);
          babyServer = created;
          return created;
        },
      );
      addTearDown(() async {
        await baby.end();
        expect(baby.snapshot.running, isFalse);
        expect(baby.snapshot.port, 0);
        expect(baby.previewStream, isNull);
        expect(babyCapture.current, isNull);
        expect(babyServer?.port ?? 0, 0);
        expect(babyServer?.clientCount ?? 0, 0);
        for (final media in babyMedia) {
          expect(media.connection, isNull);
        }
      });

      await baby.start();
      expect(baby.snapshot.port, greaterThan(0));
      await waitUntil(
        tester,
        () => baby.previewStream != null && baby.snapshot.cameraOk,
        const Duration(seconds: 15),
        label: () =>
            'baby camera missing before a parent preview=${baby.previewStream != null} cameraOk=${baby.snapshot.cameraOk}',
      );
      _step('baby started port=${baby.snapshot.port} camera before parent');
      await waitUntil(
        tester,
        () => baby.snapshot.mic != BabyMic.checking,
        const Duration(seconds: 10),
        label: () => 'microphone test gave no verdict',
      );
      _step('microphone test ${baby.snapshot.mic.name}');
      expect(baby.snapshot.mic, BabyMic.ok);

      await _tapLabel(tester, 'Parent phone', 'هاتف الوالدين');
      await waitUntil(
        tester,
        () =>
            find.text('Connect').evaluate().isNotEmpty ||
            find.text('اتصال').evaluate().isNotEmpty ||
            find.text('Ready on the same network').evaluate().isNotEmpty ||
            find.text('جاهز على نفس الشبكة').evaluate().isNotEmpty,
        const Duration(seconds: 30),
        label: () => 'baby phone not listed',
      );
      if (find.text('Connect').evaluate().isNotEmpty) {
        await tester.tap(find.text('Connect').first);
      } else if (find.text('اتصال').evaluate().isNotEmpty) {
        await tester.tap(find.text('اتصال').first);
      } else {
        await getIt<ParentSessionRepository>().connect(
          NearbyPhone(
            id: baby.snapshot.babyId,
            name: 'baby',
            busy: false,
            addresses: addresses,
            port: baby.snapshot.port,
          ),
        );
      }
      await tester.pump();
      _step('join tapped');

      final parent = getIt<ParentSessionRepository>() as ParentSessionRepositoryImpl;
      final alarms = AlarmRecorder(parent);
      addTearDown(alarms.stop);
      await waitUntil(
        tester,
        () =>
            parent.snapshot.phase == ParentPhase.live &&
            find.byType(LivePage).evaluate().isNotEmpty,
        const Duration(seconds: 90),
        label: () =>
            'not live phase=${parent.snapshot.phase} link=${parent.snapshot.link}',
      );
      expect(find.byType(LiveView), findsOneWidget);
      alarms.start();
      await _waitAudio(tester, parent);

      final firstFrames = await _frames(parent);
      if (firstFrames == 0) {
        expect(
          find.text('Quiet').evaluate().isEmpty &&
              find.text('هادئ').evaluate().isEmpty,
          isTrue,
          reason: 'Quiet before the first frame',
        );
        _step('quiet absent before the first frame');
      } else {
        _step('first frame already counted frames=$firstFrames');
      }
      await _waitFrames(tester, parent, firstFrames);
      await waitUntil(
        tester,
        () => find.text('Quiet').evaluate().isNotEmpty ||
            find.text('هادئ').evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'Quiet missing within 5 s of the first frame',
      );
      _step('quiet frames grew from $firstFrames');
      alarms.check();

      await tester.tap(find.byType(LiveView));
      await tester.pump();
      await waitUntil(
        tester,
        () =>
            find.semantics.byLabel('Sound').evaluate().isEmpty &&
            find.semantics.byLabel('الصوت').evaluate().isEmpty,
        const Duration(seconds: 5),
        label: () => 'controls still visible after picture tap',
      );
      final hiddenFrames = await _frames(parent);
      await waitUntil(
        tester,
        () => find.byType(VideoSurface).evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'video surface missing while controls hidden',
      );
      await _waitFrames(tester, parent, hiddenFrames);
      final holdUntil = DateTime.now().add(const Duration(seconds: 3));
      while (DateTime.now().isBefore(holdUntil)) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      _step('controls hidden');
      alarms.check();

      await tester.tap(find.byType(LiveView));
      await tester.pump();
      await waitUntil(
        tester,
        () =>
            find.semantics.byLabel('Sound').evaluate().isNotEmpty ||
            find.semantics.byLabel('الصوت').evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'controls did not return',
      );
      _step('controls shown');
      alarms.check();

      final soundWas = parent.snapshot.soundOn;
      await _tapSemantics(tester, 'Sound', 'الصوت');
      await waitUntil(
        tester,
        () => parent.snapshot.soundOn != soundWas,
        const Duration(seconds: 5),
        label: () => 'sound did not toggle',
      );
      await _tapSemantics(tester, 'Sound', 'الصوت');
      await waitUntil(
        tester,
        () => parent.snapshot.soundOn == soundWas,
        const Duration(seconds: 5),
        label: () => 'sound did not toggle back',
      );
      _step('sound off and on');
      alarms.check();

      if (parent.snapshot.torch == TorchState.none) {
        expect(parent.snapshot.torch, TorchState.none);
        _step('flash dimmed torch=${parent.snapshot.torch}');
      } else {
        final flashWas = parent.snapshot.torch;
        await _tapSemantics(tester, 'Flashlight', 'الفلاش');
        await waitUntil(
          tester,
          () => parent.snapshot.torch != flashWas,
          const Duration(seconds: 5),
          label: () => 'flash did not toggle',
        );
        if (parent.snapshot.torch != TorchState.on) {
          await _tapSemantics(tester, 'Flashlight', 'الفلاش');
          await waitUntil(
            tester,
            () => parent.snapshot.torch == TorchState.on,
            const Duration(seconds: 5),
            label: () => 'flash did not turn on torch=${parent.snapshot.torch}',
          );
        }
        expect(baby.camera.light.flashOn, isTrue);
        expect(baby.camera.light.lampOn, isFalse);
        await parent.setTorch(true, 1);
        await waitUntil(
          tester,
          () => parent.snapshot.torch == TorchState.on,
          const Duration(seconds: 5),
          label: () => 'flash left on after level 1 torch=${parent.snapshot.torch}',
        );
        _step('real flash on');
        await waitUntil(
          tester,
          () => find.byType(LiveLightBar).evaluate().isNotEmpty,
          const Duration(seconds: 5),
          label: () => 'flash level bar missing',
        );
        final levelWas = parent.snapshot.torchLevel;
        final bar = tester.getRect(find.byType(LiveLightBar));
        await tester.tapAt(Offset(bar.center.dx + 70, bar.center.dy));
        await tester.pump();
        await waitUntil(
          tester,
          () =>
              parent.snapshot.torchLevel != null &&
              parent.snapshot.torchLevel != levelWas,
          const Duration(seconds: 8),
          label: () =>
              'flash level did not change from $levelWas to ${parent.snapshot.torchLevel}',
        );
        _step(
          'flash on and level ${parent.snapshot.torchLevel} from $levelWas',
        );
      }
      alarms.check();

      baby.setInFront(false);
      await waitUntil(
        tester,
        () =>
            parent.snapshot.videoPaused &&
            (find.text('Video paused').evaluate().isNotEmpty ||
                find.text('الصورة متوقفة مؤقتًا').evaluate().isNotEmpty),
        const Duration(seconds: 8),
        label: () =>
            'video pause missing paused=${parent.snapshot.videoPaused}',
      );
      _step('video paused in background');
      baby.setInFront(true);
      await waitUntil(
        tester,
        () =>
            !parent.snapshot.videoPaused &&
            find.text('Video paused').evaluate().isEmpty &&
            find.text('الصورة متوقفة مؤقتًا').evaluate().isEmpty,
        const Duration(seconds: 8),
        label: () => 'video stayed paused after return',
      );
      _step('video resumed');
      alarms.check();

      final nightWas = parent.snapshot.nightOn;
      await _tapSemantics(tester, 'Night mode', 'الوضع الليلي');
      await waitUntil(
        tester,
        () => parent.snapshot.nightOn != nightWas,
        const Duration(seconds: 8),
        label: () => 'night did not toggle',
      );
      await _tapSemantics(tester, 'Night mode', 'الوضع الليلي');
      await waitUntil(
        tester,
        () => parent.snapshot.nightOn == nightWas,
        const Duration(seconds: 8),
        label: () => 'night did not toggle back',
      );
      _step('night on and off');
      alarms.check();

      await _tapSemantics(tester, 'Night log', 'سجل الليلة');
      await waitUntil(
        tester,
        () => find.byType(LiveLogSheet).evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'log sheet missing',
      );
      _step('log open');
      alarms.check();

      await _tapLabel(tester, 'Settings', 'الإعدادات');
      await waitUntil(
        tester,
        () => find.byType(SettingsView).evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'settings missing',
      );
      expect(parent.snapshot.phase, ParentPhase.live);
      await _tapSemantics(tester, 'Back', 'رجوع');
      await waitUntil(
        tester,
        () => find.byType(LivePage).evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'live page missing after settings',
      );
      expect(parent.snapshot.phase, ParentPhase.live);
      _step('settings and back, still live');
      alarms.check();

      if (find.byType(LiveLogSheet).evaluate().isNotEmpty) {
        final closeEn = find.descendant(
          of: find.byType(LiveLogSheet),
          matching: find.bySemanticsLabel('Close'),
        );
        final closeAr = find.descendant(
          of: find.byType(LiveLogSheet),
          matching: find.bySemanticsLabel('إغلاق'),
        );
        if (closeEn.evaluate().isNotEmpty) {
          await tester.tap(closeEn.first);
        } else {
          await tester.tap(closeAr.first);
        }
        await tester.pump();
        await waitUntil(
          tester,
          () => find.byType(LiveLogSheet).evaluate().isEmpty,
          const Duration(seconds: 5),
          label: () => 'log still open',
        );
      }
      expect(find.byType(EndSheet), findsNothing);
      _step('log closed');
      alarms.check();

      alarms.allowExpected = true;
      expect(babyServer, isNotNull);
      for (final media in List<WebrtcPeerMedia>.from(babyMedia)) {
        await media.close();
      }
      await babyServer!.stop();
      _step('baby peers and server stopped without goodbye');
      await waitUntil(
        tester,
        () =>
            parent.snapshot.link == LinkState.reconnecting ||
            find.text('Reconnecting').evaluate().isNotEmpty ||
            find.text('إعادة الاتصال').evaluate().isNotEmpty,
        const Duration(seconds: 15),
        label: () => 'did not reconnect link=${parent.snapshot.link}',
      );
      _step('reconnecting');
      await waitUntil(
        tester,
        () =>
            parent.snapshot.link == LinkState.lost ||
            find.text('Connection lost').evaluate().isNotEmpty ||
            find.text('انقطع الاتصال').evaluate().isNotEmpty,
        const Duration(seconds: 20),
        label: () => 'did not lose link=${parent.snapshot.link}',
      );
      await waitUntil(
        tester,
        () => parent.snapshot.faults.contains(FaultKind.lost),
        const Duration(seconds: 5),
        label: () => 'lost fault was not named',
      );
      _step('lost faults=${parent.snapshot.faults}');
      alarms.allowExpected = false;
      alarms.check();
      expect(find.byType(LivePage), findsOneWidget);

      await _tapSemantics(tester, 'Close', 'إغلاق');
      await waitUntil(
        tester,
        () => find.byType(EndSheet).evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'end sheet missing',
      );
      _step('end question');

      await _tapLabel(tester, 'Keep watching', 'متابعة المراقبة');
      await waitUntil(
        tester,
        () => find.byType(EndSheet).evaluate().isEmpty,
        const Duration(seconds: 5),
        label: () => 'end sheet stayed after keep',
      );
      expect(find.byType(LivePage), findsOneWidget);
      _step('keep watching');

      await _tapSemantics(tester, 'Close', 'إغلاق');
      await waitUntil(
        tester,
        () => find.byType(EndSheet).evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'end sheet missing on second close',
      );
      alarms.allowExpected = true;
      await _tapLabel(tester, 'End', 'إنهاء');
      await waitUntil(
        tester,
        () => find.byType(RoleView).evaluate().isNotEmpty,
        const Duration(seconds: 10),
        label: () => 'did not return to the first page',
      );
      await waitUntil(
        tester,
        () =>
            (parent.snapshot.phase == ParentPhase.ended ||
                parent.snapshot.phase == ParentPhase.idle) &&
            parent.connection.client?.isOpen != true &&
            parent.connection.media == null &&
            parent.snapshot.remoteStream == null,
        const Duration(seconds: 5),
        label: () =>
            'parent leftover phase=${parent.snapshot.phase} open=${parent.connection.client?.isOpen} media=${parent.connection.media != null} stream=${parent.snapshot.remoteStream != null}',
      );
      _step('ended on first page');
      alarms.check();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  testWidgets(
    'baby live back asks to end',
    (tester) async {
      await Permission.camera.request();
      await Permission.microphone.request();
      await Permission.notification.request();

      if (getIt.isRegistered<Clock>()) {
        await getIt.reset();
      }
      await configureDependencies();
      await tester.pumpWidget(const NunuApp());
      await tester.pump();

      await _tapLabel(tester, 'Baby phone', 'هاتف الطفل');
      await waitUntil(
        tester,
        () => find.byType(BabyWaitingView).evaluate().isNotEmpty,
        const Duration(seconds: 20),
        label: () => 'baby waiting page missing',
      );
      _step('baby page opened');
      final baby = getIt<BabySessionRepository>();
      await waitUntil(
        tester,
        () => baby.snapshot.mic != BabyMic.checking,
        const Duration(seconds: 10),
        label: () => 'microphone test gave no verdict',
      );
      if (baby.snapshot.mic == BabyMic.silent) {
        await _tapLabel(tester, 'Skip', 'تخطّي');
      }
      await waitUntil(
        tester,
        () {
          final hasStream = find.byType(VideoSurface).evaluate().any(
            (element) => (element.widget as VideoSurface).stream != null,
          );
          return baby.previewStream != null &&
              baby.snapshot.cameraOk &&
              hasStream &&
              find.byType(RTCVideoView).evaluate().isNotEmpty;
        },
        const Duration(seconds: 15),
        label: () =>
            'baby camera missing on the waiting page preview=${baby.previewStream != null} cameraOk=${baby.snapshot.cameraOk}',
      );
      await waitUntil(
        tester,
        () => DiagnosticsLog.lines.any((line) => line.contains('camera picture')),
        const Duration(seconds: 5),
        label: () => 'camera picture missing from the diagnostics log',
      );
      for (final line in DiagnosticsLog.lines) {
        if (line.contains('camera stream') || line.contains('camera picture')) {
          _step(line);
        }
      }
      _step('baby waiting camera before parent');

      final addresses = await localLanAddresses();
      expect(addresses, isNotEmpty, reason: 'no private address: $addresses');
      final parent = ParentSessionRepositoryImpl(
        clock: getIt<Clock>(),
        native: MethodChannelNunuNative(),
        discovery: DiscoveryRepositoryImpl(),
        mediaFactory: ({localStream}) =>
            WebrtcPeerMedia(clock: getIt<Clock>()),
        alerts: _NoAlerts(),
      );
      addTearDown(parent.end);
      await parent.startFind();
      await parent.connect(
        NearbyPhone(
          id: baby.snapshot.babyId,
          name: 'baby',
          busy: false,
          addresses: addresses,
          port: baby.snapshot.port,
        ),
      );
      await waitUntil(
        tester,
        () =>
            parent.snapshot.phase == ParentPhase.live &&
            find.byType(BabyLiveView).evaluate().isNotEmpty,
        const Duration(seconds: 90),
        label: () =>
            'baby not live phase=${parent.snapshot.phase} watching=${baby.snapshot.watching}',
      );
      _step('baby live');

      await tester.binding.handlePopRoute();
      await tester.pump();
      await waitUntil(
        tester,
        () =>
            find.byType(EndSheet).evaluate().isNotEmpty &&
            (find.text('Parents will no longer see or hear the baby').evaluate().isNotEmpty ||
                find
                    .text('لن يرى الوالدان الطفل أو يسمعاه')
                    .evaluate()
                    .isNotEmpty),
        const Duration(seconds: 5),
        label: () => 'baby back did not ask to end',
      );
      _step('baby back asks to end');

      await tester.pump(const Duration(milliseconds: 400));
      final keep = find.text('Keep watching').evaluate().isNotEmpty
          ? find.text('Keep watching')
          : find.text('متابعة المراقبة');
      await tester.ensureVisible(keep);
      await tester.pump();
      await _tapLabel(tester, 'Keep watching', 'متابعة المراقبة');
      await waitUntil(
        tester,
        () => find.byType(EndSheet).evaluate().isEmpty,
        const Duration(seconds: 5),
        label: () => 'baby end question stayed after keep',
      );
      expect(find.byType(BabyLiveView), findsOneWidget);
      _step('baby kept watching');

      await parent.end();
      await waitUntil(
        tester,
        () =>
            find.byType(BabyWaitingView).evaluate().isNotEmpty ||
            find.text('Skip').evaluate().isNotEmpty ||
            find.text('تخطّي').evaluate().isNotEmpty,
        const Duration(seconds: 15),
        label: () => 'baby did not return to waiting',
      );
      if (find.text('Skip').evaluate().isNotEmpty ||
          find.text('تخطّي').evaluate().isNotEmpty) {
        await _tapLabel(tester, 'Skip', 'تخطّي');
      }
      await waitUntil(
        tester,
        () => find.byType(BabyWaitingView).evaluate().isNotEmpty,
        const Duration(seconds: 5),
        label: () => 'baby did not return to waiting',
      );
      await baby.end();
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

class _NoAlerts implements ParentAlerts {
  @override
  Future<void> prepare() async {}

  @override
  Future<void> notify(ParentAlertKind kind, String body) async {}
}

void _step(String text) {
  debugPrint('${DateTime.now().toIso8601String()} $text');
}

Future<void> _tapLabel(WidgetTester tester, String en, String ar) async {
  final enFinder = find.text(en);
  final arFinder = find.text(ar);
  if (enFinder.evaluate().isNotEmpty) {
    await tester.tap(enFinder.first);
  } else {
    await tester.tap(arFinder.first);
  }
  await tester.pump();
}

Future<void> _tapSemantics(WidgetTester tester, String en, String ar) async {
  await waitUntil(
    tester,
    () =>
        find.semantics.byLabel(en).evaluate().isNotEmpty ||
        find.semantics.byLabel(ar).evaluate().isNotEmpty,
    const Duration(seconds: 5),
    label: () => '$en / $ar missing',
  );
  final enFinder = find.bySemanticsLabel(en);
  final arFinder = find.bySemanticsLabel(ar);
  if (enFinder.evaluate().isNotEmpty) {
    await tester.tap(enFinder.first);
  } else {
    await tester.tap(arFinder.first);
  }
  await tester.pump();
}

Future<int> _audioBytes(ParentSessionRepositoryImpl parent) async {
  final media = parent.connection.media;
  if (media is! WebrtcPeerMedia || media.connection == null) return 0;
  final reports = await media.connection!.getStats();
  var total = 0;
  for (final report in reports) {
    if (report.type != 'inbound-rtp') continue;
    final values = report.values;
    final kind = values['kind'] ?? values['mediaType'];
    if (kind != 'audio') continue;
    total += (values['bytesReceived'] as num?)?.toInt() ?? 0;
  }
  return total;
}

Future<void> _waitAudio(
  WidgetTester tester,
  ParentSessionRepositoryImpl parent,
) async {
  final before = await _audioBytes(parent);
  final deadline = DateTime.now().add(const Duration(seconds: 8));
  while (DateTime.now().isBefore(deadline)) {
    if (await _audioBytes(parent) > before) return;
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('parent audio did not grow from $before');
}

Future<int> _frames(ParentSessionRepositoryImpl parent) async {
  final media = parent.connection.media;
  if (media is! WebrtcPeerMedia) return 0;
  return inboundFrames(media.connection);
}

Future<void> _waitFrames(
  WidgetTester tester,
  ParentSessionRepositoryImpl parent,
  int before,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(deadline)) {
    if (await _frames(parent) > before) return;
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('frames did not grow from $before');
}
