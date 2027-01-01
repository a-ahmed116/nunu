import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/domain/baby_session_repository.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/session_message.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

bool _loopbackHost(String host) =>
    host == '127.0.0.1' || isAllowedConnectHost(host);

Future<void> _pump(FakeClock clock, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    clock.elapse(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

Future<void> _waitUntil(
  FakeClock clock,
  bool Function() ready, {
  int steps = 200,
}) async {
  for (var i = 0; i < steps; i++) {
    if (ready()) return;
    clock.elapse(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 25));
  }
  fail('timeout');
}

class _Harness {
  _Harness({
    Duration captureDelay = Duration.zero,
    Duration parentOpenDelay = Duration.zero,
    bool microphone = true,
  }) {
    clock = FakeClock();
    pairing = MediaPairing(parentOpenDelay: parentOpenDelay);
    nativeBaby = FakeNative();
    nativeBaby.onExposure = () {
      capture.torch = false;
    };
    nativeParent = FakeNative();
    capture = FakeCapture(openDelay: captureDelay);
    discoveryBaby = FakeDiscovery();
    discoveryParent = FakeDiscovery();
    alerts = FakeAlerts();
    baby = BabySessionRepositoryImpl(
      clock: clock,
      native: nativeBaby,
      discovery: discoveryBaby,
      capture: capture,
      mediaFactory: ({localStream}) =>
          pairing.baby(localStream: localStream ?? capture.current?.stream),
      cryPlatform: CryPlatform.android,
      mediaAllowed: () async => (camera: true, microphone: microphone),
      serverFactory: (name) {
        server = SessionServer(
          addressCheck: isAllowedRemoteOrLoopback,
          deviceName: name,
        );
        _socketWatch = server.messages.listen((inbound) {
          if (!sockets.contains(inbound.client)) sockets.add(inbound.client);
        });
        return server;
      },
    );
    parent = ParentSessionRepositoryImpl(
      clock: clock,
      native: nativeParent,
      discovery: discoveryParent,
      mediaFactory: ({localStream}) => pairing.parent(),
      alerts: alerts,
      clientFactory: () {
        clientOpens += 1;
        return SessionClient(hostCheck: _loopbackHost);
      },
      settings: AppSettings.defaults(),
    );
  }

  var clientOpens = 0;

  late final FakeClock clock;
  late final MediaPairing pairing;
  late final FakeNative nativeBaby;
  late final FakeNative nativeParent;
  late final FakeCapture capture;
  late final FakeDiscovery discoveryBaby;
  late final FakeDiscovery discoveryParent;
  late final FakeAlerts alerts;
  late final BabySessionRepositoryImpl baby;
  late final ParentSessionRepositoryImpl parent;
  late SessionServer server;
  final sockets = <SessionClientHandle>[];
  StreamSubscription<SessionInbound>? _socketWatch;

  NearbyPhone get phone => NearbyPhone(
    id: baby.snapshot.babyId,
    name: 'TestPhone',
    busy: false,
    addresses: const ['127.0.0.1'],
    port: baby.snapshot.port,
  );

  Future<void> connect() async {
    await baby.start();
    await parent.startFind();
    await parent.connect(phone);
    await _waitUntil(clock, () => parent.snapshot.link == LinkState.live);
  }

  Future<void> dropFromServer() async {
    for (final handle in List<SessionClientHandle>.from(sockets)) {
      try {
        await handle.socket.close();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    await _socketWatch?.cancel();
    await parent.end();
    await baby.end();
    await nativeBaby.close();
    await nativeParent.close();
    await discoveryBaby.dispose();
    await discoveryParent.dispose();
  }
}

void main() {
  test('silence on a live link is a lost fault with no sound', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.pairing.babies.last.close();
    harness.clock.elapse(const Duration(seconds: 13));
    await _pump(harness.clock, steps: 4);
    expect(harness.parent.snapshot.faults, contains(FaultKind.lost));
    expect(harness.nativeParent.plays, isEmpty);
  });

  test('a socket that never offers becomes unreachable after 15 s', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final silent = SessionServer(
      addressCheck: isAllowedRemoteOrLoopback,
      deviceName: 'silent',
    );
    await silent.start();
    addTearDown(silent.stop);
    await harness.parent.connect(
      NearbyPhone(
        id: 'silent-baby-id-0001',
        name: 'silent',
        busy: false,
        addresses: const ['127.0.0.1'],
        port: silent.port,
      ),
    );
    harness.clock.elapse(const Duration(seconds: 15));
    await _pump(harness.clock, steps: 4);
    expect(harness.parent.snapshot.phase, ParentPhase.unreachable);
    expect(harness.parent.snapshot.faults, isEmpty);
  });

  test('one cry is one log entry with the same id at the end', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 16; i++) {
      harness.nativeBaby.emit(CryMeasured(0.8));
      harness.clock.elapse(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.events.isNotEmpty,
    );
    expect(harness.parent.snapshot.events, hasLength(1));
    expect(harness.parent.snapshot.events.single.lengthMs, isNull);
    final id = harness.parent.snapshot.events.single.id;
    harness.clock.elapse(const Duration(seconds: 6));
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.events.single.lengthMs != null,
    );
    expect(harness.parent.snapshot.events, hasLength(1));
    expect(harness.parent.snapshot.events.single.id, id);
  });

  test('declined ended after live is a fault, not a clean end', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.baby.end();
    await _waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.phase == ParentPhase.ended ||
          harness.parent.snapshot.faults.isNotEmpty,
    );
    expect(harness.parent.snapshot.endedClean, isTrue);
    final again = _Harness();
    addTearDown(again.dispose);
    await again.connect();
    again.parent.connection.sessionId = 'missing-session-id';
    await again.dropFromServer();
    await _waitUntil(
      again.clock,
      () => again.parent.snapshot.faults.contains(FaultKind.lost),
    );
    expect(again.parent.snapshot.endedClean, isFalse);
  });

  test('reconnect waits for the previous attempt to finish', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    final opens = harness.clientOpens;
    await harness.dropFromServer();
    await _pump(harness.clock, steps: 2);
    harness.clock.elapse(const Duration(seconds: 2));
    await _waitUntil(
      harness.clock,
      () => harness.parent.connection.client?.isOpen == true,
    );
    expect(harness.clientOpens, opens + 1);
    harness.clock.elapse(const Duration(seconds: 2));
    await _pump(harness.clock, steps: 4);
    expect(harness.clientOpens, opens + 1);
  });

  test('a short socket drop keeps the live picture', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    final babies = harness.pairing.babies.length;
    final parents = harness.pairing.parents.length;
    await harness.dropFromServer();
    await _pump(harness.clock, steps: 2);
    expect(harness.parent.connection.client?.isOpen, isNot(true));
    harness.clock.elapse(const Duration(seconds: 2));
    await _waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.link == LinkState.live &&
          harness.parent.connection.client?.isOpen == true &&
          harness.pairing.parents.last.channelOpen,
    );
    expect(harness.pairing.babies.length, babies);
    expect(harness.pairing.parents.length, parents);
    expect(harness.parent.snapshot.faults, isEmpty);
  });

  test('camera close during opening leaves the camera off', () async {
    final harness = _Harness(captureDelay: const Duration(milliseconds: 80));
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await harness.baby.end();
    await connecting;
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(harness.capture.current, isNull);
    expect(harness.baby.snapshot.running, isFalse);
  });

  test('torch timeout tells night control the torch is off', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.setTorch(true);
    await _pump(harness.clock, steps: 4);
    expect(harness.baby.night.decider.state.nightOn, isFalse);
    harness.clock.elapse(const Duration(seconds: 60));
    await _pump(harness.clock, steps: 2);
    expect(harness.capture.torch, isFalse);
    for (var i = 0; i < 6; i++) {
      harness.nativeBaby.emit(LumaMeasured(80));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(harness.baby.night.decider.state.roomLight, isTrue);
  });

  test('overlapping cry edges send one start', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 16; i++) {
      harness.nativeBaby.emit(CryMeasured(0.8));
      harness.clock.elapse(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.events.isNotEmpty,
    );
    harness.nativeBaby.emit(CryMeasured(0.8));
    harness.nativeBaby.emit(CryMeasured(0.8));
    await Future<void>.delayed(Duration.zero);
    harness.clock.elapse(const Duration(milliseconds: 500));
    await _pump(harness.clock, steps: 4);
    expect(
      harness.parent.snapshot.events.where((event) => event.lengthMs == null),
      hasLength(1),
    );
  });

  test('a parent that leaves while the camera opens is not kept', () async {
    final harness = _Harness(captureDelay: const Duration(milliseconds: 80));
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await harness.dropFromServer();
    await connecting;
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(harness.baby.snapshot.watching, 0);
    harness.clock.elapse(const Duration(minutes: 10));
    await _pump(harness.clock, steps: 4);
    expect(harness.capture.current, isNotNull);
  });

  test('declined full after live is a fault', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    final extras = <ParentSessionRepositoryImpl>[];
    for (var i = 0; i < 2; i++) {
      final extra = ParentSessionRepositoryImpl(
        clock: harness.clock,
        native: FakeNative(),
        discovery: FakeDiscovery(),
        mediaFactory: ({localStream}) => harness.pairing.parent(),
        alerts: FakeAlerts(),
        clientFactory: () => SessionClient(hostCheck: _loopbackHost),
      );
      extras.add(extra);
      addTearDown(extra.end);
      await extra.startFind();
      await extra.connect(harness.phone);
    }
    await _waitUntil(harness.clock, () => harness.baby.snapshot.watching == 3);
    await harness.dropFromServer();
    final replacement = ParentSessionRepositoryImpl(
      clock: harness.clock,
      native: FakeNative(),
      discovery: FakeDiscovery(),
      mediaFactory: ({localStream}) => harness.pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
    );
    addTearDown(replacement.end);
    await replacement.startFind();
    await replacement.connect(harness.phone);
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.faults.contains(FaultKind.lost),
    );
    expect(harness.parent.snapshot.endedClean, isFalse);
  });

  test('two parents share one camera opening', () async {
    final harness = _Harness(captureDelay: const Duration(milliseconds: 80));
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final second = ParentSessionRepositoryImpl(
      clock: harness.clock,
      native: FakeNative(),
      discovery: FakeDiscovery(),
      mediaFactory: ({localStream}) => harness.pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
    );
    addTearDown(second.end);
    await second.startFind();
    final firstConnect = harness.parent.connect(harness.phone);
    final secondConnect = second.connect(harness.phone);
    await firstConnect;
    await secondConnect;
    await _waitUntil(
      harness.clock,
      () => harness.baby.snapshot.watching == 2,
      steps: 120,
    );
    expect(harness.capture.opens, 1);
    expect(harness.capture.audioTrack?.stopped, isFalse);
  });

  test(
    'night on calls the exposure once and opens no second capture',
    () async {
      final harness = _Harness();
      addTearDown(harness.dispose);
      await harness.connect();
      final audio = harness.capture.audioTrack;
      final opens = harness.capture.opens;
      expect(audio, isNotNull);
      for (var i = 0; i < 8; i++) {
        harness.nativeBaby.emit(LumaMeasured(20));
        harness.clock.elapse(const Duration(seconds: 1));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await _waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
      await _pump(harness.clock, steps: 4);
      expect(harness.nativeBaby.exposures.where((on) => on), hasLength(1));
      expect(harness.capture.opens, opens);
      expect(audio!.stopped, isFalse);
      expect(harness.capture.audioTrack, same(audio));
    },
  );

  test('a false exposure leaves the camera without a fault', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    harness.nativeBaby.exposureOk = false;
    await harness.connect();
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await _pump(harness.clock, steps: 6);
    expect(harness.baby.camera.cameraOk, isTrue);
    expect(harness.parent.snapshot.faults, isNot(contains(FaultKind.camera)));
    expect(harness.parent.snapshot.faults, isEmpty);
  });

  test('a night change does not restart the flash limit and sends no new torch command', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.setTorch(true);
    await _pump(harness.clock, steps: 4);
    expect(harness.nativeBaby.torchLevels.last, greaterThan(0));
    expect(harness.baby.camera.torchOn, isTrue);
    final commands = harness.nativeBaby.torchLevels.length;
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await _pump(harness.clock, steps: 4);
    expect(harness.nativeBaby.exposures.where((on) => on), isNotEmpty);
    expect(harness.nativeBaby.torchLevels.length, commands);
    expect(harness.baby.camera.torchOn, isTrue);
    harness.clock.elapse(const Duration(seconds: 52));
    await _pump(harness.clock, steps: 4);
    expect(harness.baby.camera.torchOn, isFalse);
    expect(harness.nativeBaby.torchLevels.last, 0);
  });

  test('a fixed flash sends no strength and ignores a level change', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    harness.nativeBaby.torchAdjustable = false;
    await harness.connect();
    await harness.parent.setTorch(true, 0.1);
    await _pump(harness.clock, steps: 4);
    expect(harness.baby.camera.light.flashOn, isTrue);
    expect(harness.baby.camera.light.lampOn, isFalse);
    expect(harness.capture.torchLevel, 1);
    expect(harness.parent.snapshot.torchLevel, isNull);
    await harness.parent.setTorch(true, 0.9);
    await _pump(harness.clock, steps: 4);
    expect(harness.baby.camera.light.flashOn, isTrue);
    expect(harness.baby.camera.light.lampOn, isFalse);
    expect(harness.capture.torchLevel, 1);
    expect(harness.parent.snapshot.torchLevel, isNull);
  });

  test('status continues while the data channel stays open', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.connection.client?.close();
    harness.nativeBaby.emit(BatteryChanged(level: 0.5, charging: false));
    harness.clock.elapse(const Duration(seconds: 2));
    await _pump(harness.clock, steps: 6);
    expect(harness.parent.snapshot.battery, 0.5);
  });

  test('ending twice is safe', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.end();
    await harness.parent.end();
    await harness.baby.end();
    await harness.baby.end();
    expect(harness.baby.snapshot.running, isFalse);
  });

  test('ending while connecting is safe', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await Future<void>.delayed(Duration.zero);
    await harness.parent.end();
    await connecting;
    expect(harness.parent.snapshot.connecting, isFalse);
    expect(harness.parent.snapshot.phase, ParentPhase.ended);
  });

  test('ending during an ICE restart is safe', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.pairing.babies.last.failIce();
    harness.pairing.parents.last.failIce();
    await _pump(harness.clock, steps: 4);
    await harness.parent.end();
    await harness.baby.end();
    expect(harness.baby.snapshot.running, isFalse);
  });

  test('a false night exposure raises no fault', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 30; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(harness.capture.opens, 1);
    expect(harness.parent.snapshot.faults, isEmpty);
  });

  test('camera retry gives the parent the new stream', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    harness.capture.failOpens = 1;
    await harness.baby.start();
    await harness.parent.startFind();
    await harness.parent.connect(harness.phone);
    harness.clock.elapse(const Duration(seconds: 5));
    await _waitUntil(
      harness.clock,
      () =>
          harness.capture.current != null &&
          harness.pairing.babies.isNotEmpty &&
          harness.pairing.babies.last.localStream ==
              harness.capture.current!.stream &&
          harness.parent.snapshot.link == LinkState.live,
    );
    expect(
      harness.pairing.babies.last.localStream,
      harness.capture.current!.stream,
    );
  });

  test('a closed baby channel rebuilds both peers', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.pairing.babies.last.closeChannel();
    await harness.dropFromServer();
    await _pump(harness.clock, steps: 2);
    harness.clock.elapse(const Duration(seconds: 2));
    await _waitUntil(
      harness.clock,
      () => harness.parent.connection.client?.isOpen == true,
    );
    harness.clock.elapse(const Duration(seconds: 3));
    await _waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.link == LinkState.live &&
          harness.pairing.parents.last.channelOpen &&
          harness.pairing.babies.last.channelOpen &&
          harness.pairing.parents.length == harness.pairing.babies.length,
    );
    expect(harness.pairing.parents.length, harness.pairing.babies.length);
  });

  test('night glow turns on when the exposure returns false', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 12; i++) {
      harness.nativeBaby.emit(LumaMeasured(10));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await _pump(harness.clock, steps: 8);
    expect(harness.nativeBaby.brightness, contains(0.35));
    expect(harness.capture.opens, 1);
  });

  test('a held parent gets the new stream after the camera reopens', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.dropFromServer();
    await _pump(harness.clock, steps: 2);
    await _waitUntil(harness.clock, () => harness.baby.snapshot.watching == 0);
    harness.capture.failOpens = 1;
    await harness.baby.camera.close();
    await harness.baby.camera.ensureOpen();
    harness.clock.elapse(const Duration(seconds: 5));
    await _waitUntil(
      harness.clock,
      () => harness.capture.opens >= 2 && harness.capture.current != null,
    );
    await harness.dropFromServer();
    await _waitUntil(
      harness.clock,
      () => harness.baby.snapshot.watching == 0,
    );
    final stream = harness.capture.current!.stream;
    expect(harness.pairing.babies.last.localStream, stream);
    harness.clock.elapse(const Duration(seconds: 2));
    await _waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.link == LinkState.live &&
          harness.parent.connection.client?.isOpen == true &&
          harness.pairing.babies.isNotEmpty &&
          harness.pairing.babies.last.localStream == stream,
    );
    expect(harness.pairing.babies.last.localStream, stream);
  });

  test('end during the opening leaves no open media', () async {
    final harness = _Harness(parentOpenDelay: const Duration(milliseconds: 80));
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await _waitUntil(
      harness.clock,
      () => harness.pairing.parents.isNotEmpty && harness.sockets.isNotEmpty,
    );
    await harness.server.send(
      harness.sockets.last,
      const SessionMessage.offer(sdp: 'v=0 second host', restart: false),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await harness.parent.end();
    await connecting;
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(harness.pairing.parents, isNotEmpty);
    expect(harness.pairing.parents.every((media) => media.closed), isTrue);
  });

  test(
    'a parent that lost its peer takes the baby offer on a new peer',
    () async {
      final harness = _Harness();
      addTearDown(harness.dispose);
      await harness.connect();
      harness.pairing.parents.last.failIce();
      harness.pairing.babies.last.closeChannel();
      await harness.dropFromServer();
      await _pump(harness.clock, steps: 2);
      harness.clock.elapse(const Duration(seconds: 2));
      await _waitUntil(
        harness.clock,
        () => harness.parent.connection.client?.isOpen == true,
      );
      harness.clock.elapse(const Duration(seconds: 3));
      await _waitUntil(
        harness.clock,
        () =>
            harness.parent.snapshot.link == LinkState.live &&
            harness.pairing.parents.last.channelOpen &&
            harness.pairing.babies.last.channelOpen,
      );
      expect(harness.pairing.parents.last.hadOffer, isTrue);
    },
  );

  test('reopening during night sends the exposure again', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await _pump(harness.clock, steps: 4);
    final before = harness.nativeBaby.exposures.where((on) => on).length;
    expect(before, greaterThanOrEqualTo(1));
    final analysisBefore = harness.nativeBaby.analysisStarts;
    harness.capture.failOpens = 1;
    await harness.baby.camera.close();
    await harness.baby.camera.ensureOpen();
    harness.clock.elapse(const Duration(seconds: 5));
    await _waitUntil(
      harness.clock,
      () =>
          harness.capture.current != null &&
          harness.nativeBaby.analysisStarts > analysisBefore,
    );
    await _pump(harness.clock, steps: 4);
    expect(
      harness.nativeBaby.exposures.where((on) => on).length,
      greaterThan(before),
    );
  });

  test('busy means three connected parents', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    expect(harness.discoveryBaby.busy, isFalse);
    final extras = <ParentSessionRepositoryImpl>[];
    for (var i = 0; i < 2; i++) {
      final extra = ParentSessionRepositoryImpl(
        clock: harness.clock,
        native: FakeNative(),
        discovery: FakeDiscovery(),
        mediaFactory: ({localStream}) => harness.pairing.parent(),
        alerts: FakeAlerts(),
        clientFactory: () => SessionClient(hostCheck: _loopbackHost),
      );
      extras.add(extra);
      addTearDown(extra.end);
      await extra.startFind();
      await extra.connect(harness.phone);
    }
    await _waitUntil(harness.clock, () => harness.baby.snapshot.watching == 3);
    await _pump(harness.clock, steps: 4);
    expect(harness.discoveryBaby.busy, isTrue);
    await extras.first.end();
    await _waitUntil(harness.clock, () => harness.baby.snapshot.watching == 2);
    await _pump(harness.clock, steps: 4);
    expect(harness.discoveryBaby.busy, isFalse);
  });

  test('connecting does not report a stopped camera or mic', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    harness.pairing.holdLive = true;
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await _waitUntil(
      harness.clock,
      () =>
          harness.capture.current != null && harness.pairing.babies.isNotEmpty,
    );
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.nativeBaby.emit(MicSamplesStopped());
    harness.clock.elapse(const Duration(seconds: 8));
    await _pump(harness.clock, steps: 4);
    harness.pairing.releaseLive();
    await connecting;
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.link == LinkState.live,
    );
    harness.nativeBaby.emit(LumaMeasured(80));
    harness.nativeBaby.emit(LoudnessMeasured(0.2));
    await _pump(harness.clock, steps: 8);
    expect(harness.parent.snapshot.faults, isNot(contains(FaultKind.camera)));
    expect(harness.parent.snapshot.faults, isNot(contains(FaultKind.mic)));
    expect(harness.parent.snapshot.faults, isEmpty);
  });

  test('torch turned off during night exposure stays off', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.setTorch(true);
    await _pump(harness.clock, steps: 4);
    expect(harness.nativeBaby.torchLevels.last, greaterThan(0));
    final hold = Completer<void>();
    harness.nativeBaby.holdExposure = hold;
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(
      harness.clock,
      () => harness.nativeBaby.exposures.contains(true),
    );
    await harness.parent.setTorch(false);
    await _pump(harness.clock, steps: 4);
    expect(harness.baby.camera.torchOn, isFalse);
    hold.complete();
    harness.nativeBaby.holdExposure = null;
    await _pump(harness.clock, steps: 6);
    expect(harness.baby.camera.torchOn, isFalse);
    expect(harness.nativeBaby.torchLevels.last, 0);
  });

  test('close during night apply does not turn the glow back on', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    final hold = Completer<void>();
    harness.nativeBaby.holdExposure = hold;
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(10));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(
      harness.clock,
      () => harness.nativeBaby.exposures.contains(true),
    );
    final closing = harness.baby.night.close();
    hold.complete();
    harness.nativeBaby.holdExposure = null;
    await closing;
    await _pump(harness.clock, steps: 6);
    expect(harness.nativeBaby.brightness.last, isNull);
  });

  test('a stopped camera does not reopen when no parent is live', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.dropFromServer();
    await _pump(harness.clock, steps: 4);
    final opens = harness.capture.opens;
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.clock.elapse(const Duration(seconds: 20));
    await _pump(harness.clock, steps: 6);
    expect(harness.capture.opens, opens);
  });

  test('a stopped camera reopens after 10 s when a parent has been live',
      () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.clock.elapse(const Duration(seconds: 5));
    await _pump(harness.clock, steps: 2);
    final opens = harness.capture.opens;
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.clock.elapse(const Duration(seconds: 10));
    await _pump(harness.clock, steps: 4);
    harness.clock.elapse(const Duration(seconds: 5));
    await _waitUntil(
      harness.clock,
      () => harness.capture.opens > opens && harness.capture.current != null,
    );
    expect(harness.capture.opens, greaterThan(opens));
  });

  test('a dead camera is named once across reopen attempts', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.clock.elapse(const Duration(seconds: 5));
    await _pump(harness.clock, steps: 2);
    harness.parent.setAppInFront(false);
    harness.nativeBaby.emit(CameraFramesStopped());
    for (var i = 0; i < 30; i++) {
      harness.clock.elapse(const Duration(seconds: 1));
      await _pump(harness.clock, steps: 2);
    }
    expect(harness.alerts.notices, hasLength(1));
    expect(harness.nativeParent.plays, isEmpty);
  });

  test('a live parent sees a stopped camera after 5 s', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.nativeBaby.emit(MicSamplesStopped());
    harness.clock.elapse(const Duration(seconds: 5));
    await _waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.faults.contains(FaultKind.camera) &&
          harness.parent.snapshot.faults.contains(FaultKind.mic),
    );
    expect(harness.parent.snapshot.faults, contains(FaultKind.camera));
    expect(harness.parent.snapshot.faults, contains(FaultKind.mic));
  });

  Future<void> elapseSeconds(_Harness harness, int seconds) async {
    for (var i = 0; i < seconds; i++) {
      harness.clock.elapse(const Duration(seconds: 1));
      harness.nativeBaby.emit(LumaMeasured(80));
      await _pump(harness.clock, steps: 2);
    }
  }

  Future<void> joinAfterSilentMic(_Harness harness) async {
    await harness.baby.start();
    await _waitUntil(harness.clock, () => harness.capture.current != null);
    harness.nativeBaby.emit(MicSamplesStopped());
    await elapseSeconds(harness, 3);
    await harness.parent.startFind();
    await harness.parent.connect(harness.phone);
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.link == LinkState.live,
    );
  }

  test('a silent mic while waiting never closes the camera', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.baby.start();
    await _waitUntil(harness.clock, () => harness.capture.current != null);
    final opens = harness.capture.opens;
    harness.nativeBaby.emit(LumaMeasured(80));
    harness.nativeBaby.emit(MicSamplesStopped());
    await elapseSeconds(harness, 90);
    expect(harness.capture.opens, opens);
    expect(harness.baby.camera.micOk, isTrue);
  });

  test('a mic that sounds after the parent joins raises no fault', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await joinAfterSilentMic(harness);
    await elapseSeconds(harness, 1);
    harness.nativeBaby.emit(LoudnessMeasured(0.2));
    await elapseSeconds(harness, 9);
    expect(harness.parent.snapshot.faults, isNot(contains(FaultKind.mic)));
  });

  test('a mic that stays silent after the parent joins stays named', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await joinAfterSilentMic(harness);
    final opens = harness.capture.opens;
    await elapseSeconds(harness, 10);
    expect(harness.parent.snapshot.faults, contains(FaultKind.mic));
    await elapseSeconds(harness, 30);
    expect(harness.capture.opens, greaterThan(opens));
    expect(harness.parent.snapshot.faults, contains(FaultKind.mic));
    expect(harness.nativeParent.plays, isEmpty);
  });

  test('a dead mic stops reopening the camera once the parent leaves', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await joinAfterSilentMic(harness);
    await elapseSeconds(harness, 10);
    expect(harness.baby.camera.micOk, isFalse);
    await harness.parent.end();
    await _waitUntil(harness.clock, () => harness.baby.snapshot.watching == 0);
    await elapseSeconds(harness, 15);
    final opens = harness.capture.opens;
    await elapseSeconds(harness, 90);
    expect(harness.capture.opens, opens);
  });

  test('a mic that stops under a settled parent raises the fault', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.nativeBaby.emit(LoudnessMeasured(0.2));
    await elapseSeconds(harness, 6);
    harness.nativeBaby.emit(MicSamplesStopped());
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.faults.contains(FaultKind.mic),
    );
    expect(harness.baby.camera.micOk, isFalse);
  });

  test('a mic fault is silent and is not notified, a lost one is', () async {
    final harness = _Harness(microphone: false);
    addTearDown(harness.dispose);
    await harness.connect();
    harness.parent.setAppInFront(false);
    await elapseSeconds(harness, 6);
    expect(harness.parent.snapshot.faults, [FaultKind.mic]);
    expect(harness.nativeParent.plays, isEmpty);
    expect(harness.alerts.notices, isEmpty);
    await harness.pairing.babies.last.close();
    harness.clock.elapse(const Duration(seconds: 13));
    await _pump(harness.clock, steps: 4);
    expect(harness.parent.snapshot.faults, contains(FaultKind.lost));
    expect(harness.alerts.notices, hasLength(1));
  });

  test('a refused microphone starts without audio and never reopens', () async {
    final harness = _Harness(microphone: false);
    addTearDown(harness.dispose);
    await harness.connect();
    expect(harness.capture.current!.audioTrackId, isNull);
    expect(harness.nativeBaby.analysisAudio, ['']);
    expect(harness.baby.snapshot.mic, BabyMic.refused);
    await elapseSeconds(harness, 90);
    expect(harness.capture.opens, 1);
    expect(harness.capture.listens, 0);
    expect(harness.parent.snapshot.link, LinkState.live);
    expect(harness.parent.snapshot.faults, [FaultKind.mic]);
  });
}
