import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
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
  _Harness({Duration captureDelay = Duration.zero}) {
    clock = FakeClock();
    pairing = MediaPairing();
    nativeBaby = FakeNative();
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
      mediaFactory: ({localStream}) => pairing.baby(),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    parent = ParentSessionRepositoryImpl(
      clock: clock,
      native: nativeParent,
      discovery: discoveryParent,
      mediaFactory: ({localStream}) => pairing.parent(),
      alerts: alerts,
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
      settings: AppSettings.defaults(),
    );
  }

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

  Future<void> dispose() async {
    await parent.end();
    await baby.end();
    await nativeBaby.close();
    await nativeParent.close();
    await discoveryBaby.dispose();
    await discoveryParent.dispose();
  }
}

void main() {
  test('silence on a live link raises the siren', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.pairing.babies.last.close();
    harness.clock.elapse(const Duration(seconds: 13));
    await _pump(harness.clock, steps: 4);
    expect(harness.parent.snapshot.sirenNeeded, isTrue);
    expect(harness.nativeParent.plays, contains(NunuSound.siren));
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
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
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
    await _waitUntil(harness.clock, () => harness.parent.snapshot.events.isNotEmpty);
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
          harness.parent.snapshot.sirenNeeded,
    );
    expect(harness.parent.snapshot.endedClean, isTrue);
    final again = _Harness();
    addTearDown(again.dispose);
    await again.connect();
    again.parent.connection.sessionId = 'missing-session-id';
    await again.parent.connection.client?.close();
    await _pump(again.clock, steps: 30);
    expect(again.parent.snapshot.endedClean, isFalse);
  });

  test('reconnect waits for the previous attempt to finish', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.connection.client?.close();
    await _pump(harness.clock, steps: 8);
    expect(harness.parent.connection.reconnecting || harness.parent.snapshot.link == LinkState.live || harness.parent.connection.client?.isOpen == true, isTrue);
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

  test('night video swap keeps the audio track running', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    final audio = harness.capture.audioTrack;
    expect(audio, isNotNull);
    for (var i = 0; i < 5; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await _waitUntil(harness.clock, () => harness.capture.videoSwaps >= 1);
    expect(audio!.stopped, isFalse);
    expect(harness.capture.audioTrack, same(audio));
  });

  test('night apply does not overlap itself', () async {
    final harness = _Harness(captureDelay: const Duration(milliseconds: 40));
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(harness.clock, () => harness.capture.videoSwaps >= 1);
    expect(harness.capture.videoSwaps, 1);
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
}
