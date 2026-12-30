import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/data/webrtc_baby_capture.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_bloc.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_event.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_state.dart';
import 'package:nunu/features/parent/data/parent_alerts.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_event.dart';
import 'package:nunu/features/parent/presentation/bloc/live_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/live_event.dart';
import 'package:nunu/features/parent/presentation/bloc/live_state.dart';
import 'package:nunu/features/session/data/discovery_repository_impl.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/data/webrtc_peer_media.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('baby and parent run one live session', (tester) async {
    await Permission.camera.request();
    await Permission.microphone.request();
    await Permission.notification.request();

    const clock = SystemClock();
    final inner = MethodChannelNunuNative();
    final ledger = _ServiceLedger();
    final plays = <NunuSound>[];
    final babyNative = _TestNative(inner, ledger, plays);
    final parentNative = _TestNative(inner, ledger, plays);
    final capture = WebrtcBabyCapture();
    final babyDiscovery = DiscoveryRepositoryImpl();
    final parentDiscovery = DiscoveryRepositoryImpl();
    final babyMedia = <WebrtcPeerMedia>[];
    final parentMedia = <WebrtcPeerMedia>[];
    final sockets = <SessionClientHandle>[];
    SessionServer? server;
    final renderer = RTCVideoRenderer();
    await renderer.initialize();

    final babySession = BabySessionRepositoryImpl(
      clock: clock,
      native: babyNative,
      discovery: babyDiscovery,
      capture: capture,
      mediaFactory: ({localStream}) {
        final media = WebrtcPeerMedia(
          localStream: localStream is MediaStream ? localStream : null,
          clock: clock,
        );
        babyMedia.add(media);
        return media;
      },
      cryPlatform: CryPlatform.android,
      serverFactory: (name) {
        final created = SessionServer(deviceName: name);
        server = created;
        created.messages.listen((inbound) {
          if (!sockets.contains(inbound.client)) sockets.add(inbound.client);
        });
        return created;
      },
    );
    final parentSession = ParentSessionRepositoryImpl(
      clock: clock,
      native: parentNative,
      discovery: parentDiscovery,
      mediaFactory: ({localStream}) {
        final media = WebrtcPeerMedia(clock: clock);
        parentMedia.add(media);
        return media;
      },
      alerts: _NoAlerts(),
    );
    final babyBloc = BabyBloc(session: babySession, clock: clock);
    final findBloc = FindPhoneBloc(
      session: parentSession,
      discovery: parentDiscovery,
    );
    final liveBloc = LiveBloc(session: parentSession, clock: clock);

    addTearDown(() async {
      await renderer.dispose();
      if (!babyBloc.isClosed) await babyBloc.close();
      if (!findBloc.isClosed) await findBloc.close();
      if (!liveBloc.isClosed) await liveBloc.close();
      await babyDiscovery.dispose();
      await parentDiscovery.dispose();
    });

    var stepAt = DateTime.now();
    void mark(String name) {
      final now = DateTime.now();
      debugPrint(
        'step $name ${now.toIso8601String()} +${now.difference(stepAt).inMilliseconds} ms',
      );
      stepAt = now;
    }

    babyBloc.add(const BabyEvent.started());
    await _waitUntil(
      tester,
      () => babySession.snapshot.running && babySession.snapshot.qr.isNotEmpty,
      const Duration(seconds: 30),
    );
    babyBloc.add(const BabyEvent.qrShown());
    await _waitUntil(
      tester,
      () => babyBloc.state.phase == BabyPhase.qr && babyBloc.state.qr.isNotEmpty,
      const Duration(seconds: 10),
    );
    mark('baby qr');

    final target = parentDiscovery.parseQr(babyBloc.state.qr);
    expect(target, isNotNull);
    findBloc.add(const FindPhoneEvent.started());
    liveBloc.add(const LiveEvent.started());
    findBloc.add(FindPhoneEvent.scanJoined(target: target!));
    await _waitUntil(
      tester,
      () => parentSession.snapshot.phase == ParentPhase.connecting,
      const Duration(seconds: 20),
    );
    mark('connecting');
    await _waitUntil(
      tester,
      () =>
          parentSession.snapshot.link == LinkState.live &&
          liveBloc.state.status == LiveStatus.quiet &&
          babyBloc.state.phase == BabyPhase.live,
      const Duration(seconds: 90),
    );
    mark('live');

    await _waitUntil(
      tester,
      () => liveBloc.state.battery != null,
      const Duration(seconds: 20),
    );
    expect(parentSession.snapshot.remoteStream, isNotNull);
    final remote = parentSession.snapshot.remoteStream;
    if (remote is MediaStream) {
      renderer.srcObject = remote;
    }
    final framesAtLive = await _inboundVideo(parentMedia.last);
    await _waitFrames(tester, parentMedia.last, framesAtLive);
    mark('picture');

    await findBloc.close();
    expect(findBloc.isClosed, isTrue);
    mark('find closed');

    liveBloc.add(const LiveEvent.nightToggled());
    await _waitUntil(
      tester,
      () => liveBloc.state.nightOn,
      const Duration(seconds: 20),
    );
    final framesNight = await _inboundVideo(parentMedia.last);
    await _waitFrames(tester, parentMedia.last, framesNight);
    mark('night on');
    liveBloc.add(const LiveEvent.nightToggled());
    await _waitUntil(
      tester,
      () => !liveBloc.state.nightOn,
      const Duration(seconds: 20),
    );
    final framesDay = await _inboundVideo(parentMedia.last);
    await _waitFrames(tester, parentMedia.last, framesDay);
    mark('night off');

    liveBloc.add(const LiveEvent.soundToggled());
    await _waitUntil(
      tester,
      () => !liveBloc.state.soundOn,
      const Duration(seconds: 10),
    );
    mark('sound off');
    liveBloc.add(const LiveEvent.soundToggled());
    await _waitUntil(
      tester,
      () => liveBloc.state.soundOn,
      const Duration(seconds: 10),
    );
    mark('sound on');

    final timerBeforeDrop = liveBloc.state.timer;
    debugPrint(
      'before drop sockets=${sockets.length} clientOpen=${parentSession.connection.client?.isOpen} link=${parentSession.snapshot.link}',
    );
    await _drop(sockets);
    await _waitUntil(
      tester,
      () => parentSession.connection.client?.isOpen != true,
      const Duration(seconds: 10),
    );
    mark('socket closed');
    var sawReconnecting = false;
    final reconnectDeadline = DateTime.now().add(const Duration(seconds: 3));
    while (DateTime.now().isBefore(reconnectDeadline)) {
      if (parentSession.snapshot.link == LinkState.reconnecting ||
          liveBloc.state.status == LiveStatus.reconnecting) {
        sawReconnecting = true;
        break;
      }
      await tester.pump(const Duration(milliseconds: 100));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    debugPrint(
      'after drop sawReconnecting=$sawReconnecting link=${parentSession.snapshot.link} status=${liveBloc.state.status}',
    );
    mark('reconnecting');
    await _waitUntil(
      tester,
      () =>
          parentSession.snapshot.link == LinkState.live &&
          liveBloc.state.status == LiveStatus.quiet &&
          parentSession.connection.client?.isOpen == true,
      const Duration(seconds: 90),
    );
    expect(findBloc.isClosed, isTrue);
    expect(liveBloc.state.timer, greaterThan(timerBeforeDrop));
    final framesResume = await _inboundVideo(parentMedia.last);
    await _waitFrames(tester, parentMedia.last, framesResume);
    mark('live again');

    babyBloc.add(const BabyEvent.endPressed());
    await _waitUntil(
      tester,
      () => liveBloc.state.ended == ParentEndReason.babyEnd,
      const Duration(seconds: 20),
    );
    expect(plays, isNot(contains(NunuSound.siren)));
    expect(liveBloc.state.alarmOn, isFalse);
    mark('baby end');

    await liveBloc.close();
    await babyBloc.close();
    await _waitUntil(
      tester,
      () =>
          parentMedia.every((media) => media.connection == null) &&
          babyMedia.every((media) => media.connection == null) &&
          !ledger.running &&
          capture.current == null,
      const Duration(seconds: 15),
    );
    expect(server, isNotNull);
    expect(sawReconnecting, isTrue);
    mark('closed');
  });
}

class _NoAlerts implements ParentAlerts {
  @override
  Future<void> prepare() async {}

  @override
  Future<void> notify(ParentAlertKind kind, String body) async {}
}

class _ServiceLedger {
  var starts = 0;
  var stops = 0;
  bool get running => starts > stops;
}

class _TestNative implements NunuNative {
  _TestNative(this.inner, this.ledger, this.plays);

  final NunuNative inner;
  final _ServiceLedger ledger;
  final List<NunuSound> plays;

  @override
  Stream<NativeEvent> get events => inner.events;

  @override
  Future<bool> isPipSupported() => inner.isPipSupported();

  @override
  Future<bool> attachPip({
    required String remoteTrackId,
    required bool autoEnter,
    required int width,
    required int height,
  }) {
    return inner.attachPip(
      remoteTrackId: remoteTrackId,
      autoEnter: autoEnter,
      width: width,
      height: height,
    );
  }

  @override
  Future<void> setPipAutoEnter(bool enabled) => inner.setPipAutoEnter(enabled);

  @override
  Future<void> setPipRim(PipRim rim) => inner.setPipRim(rim);

  @override
  Future<void> detachPip() => inner.detachPip();

  @override
  Future<void> startService({
    required MonitorRole role,
    required String title,
  }) async {
    ledger.starts += 1;
    await inner.startService(role: role, title: title);
  }

  @override
  Future<void> stopService() async {
    ledger.stops += 1;
    await inner.stopService();
  }

  @override
  Future<void> startAnalysis({
    required String videoTrackId,
    required String audioTrackId,
  }) {
    return inner.startAnalysis(
      videoTrackId: videoTrackId,
      audioTrackId: audioTrackId,
    );
  }

  @override
  Future<void> stopAnalysis() => inner.stopAnalysis();

  @override
  Future<void> setNightProcessing(bool enabled) =>
      inner.setNightProcessing(enabled);

  @override
  Future<bool> setNightExposure(bool enabled) => inner.setNightExposure(enabled);

  @override
  Future<void> play(NunuSound sound) async {
    plays.add(sound);
  }

  @override
  Future<void> stopSiren() async {}

  @override
  Future<void> setKeepScreenOn(bool enabled) => inner.setKeepScreenOn(enabled);

  @override
  Future<void> setScreenBrightness(double? value) =>
      inner.setScreenBrightness(value);

  @override
  Future<void> watchBattery(bool enabled) => inner.watchBattery(enabled);

  @override
  Future<void> openAppSettings() => inner.openAppSettings();

  @override
  Future<bool> isLocalNetworkDenied() => inner.isLocalNetworkDenied();
}

Future<void> _drop(List<SessionClientHandle> sockets) async {
  for (final handle in List<SessionClientHandle>.from(sockets)) {
    try {
      await handle.socket.close();
    } catch (_) {}
  }
}

Future<int> _inboundVideo(WebrtcPeerMedia media) async {
  final pc = media.connection;
  if (pc == null) return 0;
  final reports = await pc.getStats();
  var total = 0;
  for (final report in reports) {
    if (report.type != 'inbound-rtp') continue;
    final values = report.values;
    final kind = values['kind'] ?? values['mediaType'];
    if (kind != 'video') continue;
    total += (values['framesReceived'] as num?)?.toInt() ?? 0;
  }
  return total;
}

Future<void> _waitFrames(
  WidgetTester tester,
  WebrtcPeerMedia media,
  int before,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(deadline)) {
    if (await _inboundVideo(media) > before) return;
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  fail('timeout waiting for frames');
}

Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() ready,
  Duration timeout,
) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timeout');
    }
    await tester.pump(const Duration(milliseconds: 100));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
}
