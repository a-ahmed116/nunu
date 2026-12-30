import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../session_fakes.dart';
import 'session_repository_harness.dart';

void main() {
  test('one cry is one log entry with the same id at the end', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 16; i++) {
      harness.nativeBaby.emit(CryMeasured(0.8));
      harness.clock.elapse(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(
      harness.clock,
      () => harness.parent.snapshot.events.isNotEmpty,
    );
    expect(harness.parent.snapshot.events, hasLength(1));
    expect(harness.parent.snapshot.events.single.lengthMs, isNull);
    final id = harness.parent.snapshot.events.single.id;
    harness.clock.elapse(const Duration(seconds: 6));
    await waitUntil(
      harness.clock,
      () => harness.parent.snapshot.events.single.lengthMs != null,
    );
    expect(harness.parent.snapshot.events, hasLength(1));
    expect(harness.parent.snapshot.events.single.id, id);
  });

  test('camera close during opening leaves the camera off', () async {
    final harness = SessionHarness(captureDelay: const Duration(milliseconds: 80));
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
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.setTorch(true);
    await pumpClock(harness.clock, steps: 4);
    expect(harness.baby.night.decider.state.nightOn, isFalse);
    harness.clock.elapse(const Duration(seconds: 60));
    await pumpClock(harness.clock, steps: 2);
    expect(harness.capture.torch, isFalse);
    for (var i = 0; i < 6; i++) {
      harness.nativeBaby.emit(LumaMeasured(80));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(harness.baby.night.decider.state.roomLight, isTrue);
  });

  test('overlapping cry edges send one start', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 16; i++) {
      harness.nativeBaby.emit(CryMeasured(0.8));
      harness.clock.elapse(const Duration(milliseconds: 200));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(
      harness.clock,
      () => harness.parent.snapshot.events.isNotEmpty,
    );
    harness.nativeBaby.emit(CryMeasured(0.8));
    harness.nativeBaby.emit(CryMeasured(0.8));
    await Future<void>.delayed(Duration.zero);
    harness.clock.elapse(const Duration(milliseconds: 500));
    await pumpClock(harness.clock, steps: 4);
    expect(
      harness.parent.snapshot.events.where((event) => event.lengthMs == null),
      hasLength(1),
    );
  });

  test('a parent that leaves while the camera opens is not kept', () async {
    final harness = SessionHarness(captureDelay: const Duration(milliseconds: 80));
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
    await pumpClock(harness.clock, steps: 4);
    expect(harness.capture.current, isNull);
  });

  test('two parents share one camera opening', () async {
    final harness = SessionHarness(captureDelay: const Duration(milliseconds: 80));
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final second = ParentSessionRepositoryImpl(
      clock: harness.clock,
      native: FakeNative(),
      discovery: FakeDiscovery(),
      mediaFactory: ({localStream}) => harness.pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: loopbackHost),
    );
    addTearDown(second.end);
    await second.startFind();
    final firstConnect = harness.parent.connect(harness.phone);
    final secondConnect = second.connect(harness.phone);
    await firstConnect;
    await secondConnect;
    await waitUntil(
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
      final harness = SessionHarness();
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
      await waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
      await pumpClock(harness.clock, steps: 4);
      expect(harness.nativeBaby.exposures.where((on) => on), hasLength(1));
      expect(harness.capture.opens, opens);
      expect(audio!.stopped, isFalse);
      expect(harness.capture.audioTrack, same(audio));
    },
  );

  test('a false exposure leaves the camera without a fault', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    harness.nativeBaby.exposureOk = false;
    await harness.connect();
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await pumpClock(harness.clock, steps: 6);
    expect(harness.baby.camera.cameraOk, isTrue);
    expect(harness.parent.snapshot.faults, isNot(contains(FaultKind.camera)));
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
  });

  test('torch on is set again after the night exposure change', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.setTorch(true);
    await pumpClock(harness.clock, steps: 4);
    expect(harness.capture.torch, isTrue);
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await pumpClock(harness.clock, steps: 4);
    expect(harness.nativeBaby.exposures.where((on) => on), isNotEmpty);
    expect(harness.capture.torch, isTrue);
    expect(harness.baby.camera.torchOn, isTrue);
  });

  test('a false night exposure does not siren', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 30; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(harness.capture.opens, 1);
    expect(
      harness.nativeParent.plays.where((play) => play == NunuSound.siren),
      isEmpty,
    );
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
  });

  test('camera retry gives the parent the new stream', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    harness.capture.failOpens = 1;
    await harness.baby.start();
    await harness.parent.startFind();
    await harness.parent.connect(harness.phone);
    harness.clock.elapse(const Duration(seconds: 5));
    await waitUntil(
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

  test('night glow turns on when the exposure returns false', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 12; i++) {
      harness.nativeBaby.emit(LumaMeasured(10));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await pumpClock(harness.clock, steps: 8);
    expect(harness.nativeBaby.brightness, contains(0.35));
    expect(harness.capture.opens, 1);
  });

  test('a held parent gets the new stream after the camera reopens', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.dropFromServer();
    await pumpClock(harness.clock, steps: 2);
    await waitUntil(harness.clock, () => harness.baby.snapshot.watching == 0);
    harness.capture.failOpens = 1;
    await harness.baby.camera.close();
    await harness.baby.camera.ensureOpen();
    harness.clock.elapse(const Duration(seconds: 5));
    await waitUntil(
      harness.clock,
      () => harness.capture.opens >= 2 && harness.capture.current != null,
    );
    await harness.dropFromServer();
    await waitUntil(
      harness.clock,
      () => harness.baby.snapshot.watching == 0,
    );
    final stream = harness.capture.current!.stream;
    expect(harness.pairing.babies.last.localStream, stream);
    harness.clock.elapse(const Duration(seconds: 2));
    await waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.link == LinkState.live &&
          harness.parent.connection.client?.isOpen == true &&
          harness.pairing.babies.isNotEmpty &&
          harness.pairing.babies.last.localStream == stream,
    );
    expect(harness.pairing.babies.last.localStream, stream);
  });

  test('reopening during night sends the exposure again', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(harness.clock, () => harness.baby.snapshot.nightOn);
    await pumpClock(harness.clock, steps: 4);
    final before = harness.nativeBaby.exposures.where((on) => on).length;
    expect(before, greaterThanOrEqualTo(1));
    final analysisBefore = harness.nativeBaby.analysisStarts;
    harness.capture.failOpens = 1;
    await harness.baby.camera.close();
    await harness.baby.camera.ensureOpen();
    harness.clock.elapse(const Duration(seconds: 5));
    await waitUntil(
      harness.clock,
      () =>
          harness.capture.current != null &&
          harness.nativeBaby.analysisStarts > analysisBefore,
    );
    await pumpClock(harness.clock, steps: 4);
    expect(
      harness.nativeBaby.exposures.where((on) => on).length,
      greaterThan(before),
    );
  });

  test('busy means three connected parents', () async {
    final harness = SessionHarness();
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
        clientFactory: () => SessionClient(hostCheck: loopbackHost),
      );
      extras.add(extra);
      addTearDown(extra.end);
      await extra.startFind();
      await extra.connect(harness.phone);
    }
    await waitUntil(harness.clock, () => harness.baby.snapshot.watching == 3);
    await pumpClock(harness.clock, steps: 4);
    expect(harness.discoveryBaby.busy, isTrue);
    await extras.first.end();
    await waitUntil(harness.clock, () => harness.baby.snapshot.watching == 2);
    await pumpClock(harness.clock, steps: 4);
    expect(harness.discoveryBaby.busy, isFalse);
  });

  test('connecting does not report a stopped camera or mic', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    harness.pairing.holdLive = true;
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await waitUntil(
      harness.clock,
      () =>
          harness.capture.current != null && harness.pairing.babies.isNotEmpty,
    );
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.nativeBaby.emit(MicSamplesStopped());
    harness.clock.elapse(const Duration(seconds: 8));
    await pumpClock(harness.clock, steps: 4);
    harness.pairing.releaseLive();
    await connecting;
    await waitUntil(
      harness.clock,
      () => harness.parent.snapshot.link == LinkState.live,
    );
    harness.nativeBaby.emit(LumaMeasured(80));
    harness.nativeBaby.emit(LoudnessMeasured(0.2));
    await pumpClock(harness.clock, steps: 8);
    expect(harness.parent.snapshot.faults, isNot(contains(FaultKind.camera)));
    expect(harness.parent.snapshot.faults, isNot(contains(FaultKind.mic)));
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
  });

  test('torch turned off during night exposure stays off', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.setTorch(true);
    await pumpClock(harness.clock, steps: 4);
    expect(harness.capture.torch, isTrue);
    final hold = Completer<void>();
    harness.nativeBaby.holdExposure = hold;
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(20));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(
      harness.clock,
      () => harness.nativeBaby.exposures.contains(true),
    );
    await harness.parent.setTorch(false);
    await pumpClock(harness.clock, steps: 4);
    expect(harness.baby.camera.torchOn, isFalse);
    hold.complete();
    harness.nativeBaby.holdExposure = null;
    await pumpClock(harness.clock, steps: 6);
    expect(harness.baby.camera.torchOn, isFalse);
    expect(harness.capture.torch, isFalse);
  });

  test('close during night apply does not turn the glow back on', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    final hold = Completer<void>();
    harness.nativeBaby.holdExposure = hold;
    for (var i = 0; i < 8; i++) {
      harness.nativeBaby.emit(LumaMeasured(10));
      harness.clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await waitUntil(
      harness.clock,
      () => harness.nativeBaby.exposures.contains(true),
    );
    final closing = harness.baby.night.close();
    hold.complete();
    harness.nativeBaby.holdExposure = null;
    await closing;
    await pumpClock(harness.clock, steps: 6);
    expect(harness.nativeBaby.brightness.last, isNull);
  });

  test('a stopped camera does not reopen when no parent is live', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.dropFromServer();
    await pumpClock(harness.clock, steps: 4);
    final opens = harness.capture.opens;
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.clock.elapse(const Duration(seconds: 20));
    await pumpClock(harness.clock, steps: 6);
    expect(harness.capture.opens, opens);
  });

  test('a stopped camera reopens after 10 s when a parent has been live',
      () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.clock.elapse(const Duration(seconds: 5));
    await pumpClock(harness.clock, steps: 2);
    final opens = harness.capture.opens;
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.clock.elapse(const Duration(seconds: 10));
    await pumpClock(harness.clock, steps: 4);
    harness.clock.elapse(const Duration(seconds: 5));
    await waitUntil(
      harness.clock,
      () => harness.capture.opens > opens && harness.capture.current != null,
    );
    expect(harness.capture.opens, greaterThan(opens));
  });

  test('a dead camera raises one siren across reopen attempts', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.clock.elapse(const Duration(seconds: 5));
    await pumpClock(harness.clock, steps: 2);
    harness.nativeBaby.emit(CameraFramesStopped());
    for (var i = 0; i < 30; i++) {
      harness.clock.elapse(const Duration(seconds: 1));
      await pumpClock(harness.clock, steps: 2);
      // ignore: avoid_print
      print(
        't=$i sirens=${harness.nativeParent.plays.where((play) => play == NunuSound.siren).length} '
        'faults=${harness.parent.snapshot.faults} link=${harness.parent.snapshot.link} '
        'opens=${harness.capture.opens} cam=${harness.baby.camera.cameraOk}',
      );
    }
    expect(
      harness.nativeParent.plays.where((play) => play == NunuSound.siren),
      hasLength(1),
    );
  });

}
