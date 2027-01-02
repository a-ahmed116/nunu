import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/baby_camera.dart';
import 'package:nunu/features/baby/data/night_control.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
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

void main() {
  test('close during a dead-camera reopen leaves no retry', () async {
    final clock = FakeClock();
    final capture = FakeCapture();
    final native = FakeNative();
    final camera = BabyCamera(clock: clock, capture: capture, native: native);
    camera.canReopen = () => true;
    addTearDown(() async {
      await camera.close();
      await native.close();
    });
    await camera.ensureOpen();
    camera.onLuma();
    camera.onLoudness();
    camera.onCameraStopped();
    final hold = Completer<void>();
    capture.holdClose = hold;
    clock.elapse(cameraDeadAfter);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final closing = camera.close();
    hold.complete();
    capture.holdClose = null;
    await closing;
    final opens = capture.opens;
    clock.elapse(const Duration(seconds: 60));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(capture.opens, opens);
    expect(capture.current, isNull);
  });

  test(
    'ensureOpen during the reopen wait does not open a second time',
    () async {
      final clock = FakeClock();
      final capture = FakeCapture();
      final native = FakeNative();
      final camera = BabyCamera(clock: clock, capture: capture, native: native);
      camera.canReopen = () => true;
      addTearDown(() async {
        await camera.close();
        await native.close();
      });
      await camera.ensureOpen();
      camera.onLuma();
      camera.onLoudness();
      camera.onCameraStopped();
      final hold = Completer<void>();
      capture.holdClose = hold;
      clock.elapse(cameraDeadAfter);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final join = camera.ensureOpen();
      hold.complete();
      capture.holdClose = null;
      await join;
      expect(capture.opens, 2);
      expect(capture.current, isNotNull);
      camera.onLuma();
      camera.onLoudness();
      clock.elapse(cameraDeadAfter);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(capture.opens, 2);
    },
  );

  test('reopening a dead camera turns the torch flag off', () async {
    final clock = FakeClock();
    final capture = FakeCapture();
    final native = FakeNative();
    final camera = BabyCamera(clock: clock, capture: capture, native: native);
    camera.canReopen = () => true;
    addTearDown(() async {
      await camera.close();
      await native.close();
    });
    camera.setWatching(true);
    await camera.ensureOpen();
    camera.onLuma();
    camera.onLoudness();
    await camera.setTorch(true);
    expect(camera.torchOn, isTrue);
    camera.onCameraStopped();
    clock.elapse(cameraDeadAfter);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(camera.torchOn, isFalse);
    expect(capture.torch, isFalse);
    expect(camera.light.on, isFalse);
    expect(native.torchLevels.last, 0);
  });

  test(
    'night processing and exposure return after the camera reopens',
    () async {
      final clock = FakeClock();
      final pairing = MediaPairing();
      final nativeBaby = FakeNative();
      nativeBaby.exposureOk = true;
      nativeBaby.onExposure = () {};
      final nativeParent = FakeNative();
      final capture = FakeCapture();
      final discoveryBaby = FakeDiscovery();
      final discoveryParent = FakeDiscovery();
      late SessionServer server;
      final baby = BabySessionRepositoryImpl(
        clock: clock,
        native: nativeBaby,
        discovery: discoveryBaby,
        capture: capture,
        mediaFactory: ({localStream}) =>
            pairing.baby(localStream: localStream ?? capture.current?.stream),
        cryPlatform: CryPlatform.android,
        serverFactory: (name) {
          server = SessionServer(
            addressCheck: isAllowedRemoteOrLoopback,
            deviceName: name,
          );
          return server;
        },
      );
      final parent = ParentSessionRepositoryImpl(
        clock: clock,
        native: nativeParent,
        discovery: discoveryParent,
        mediaFactory: ({localStream}) => pairing.parent(),
        alerts: FakeAlerts(),
        clientFactory: () => SessionClient(hostCheck: _loopbackHost),
      );
      addTearDown(() async {
        await parent.end();
        await baby.end();
        await nativeBaby.close();
        await nativeParent.close();
        await discoveryBaby.dispose();
        await discoveryParent.dispose();
      });
      await baby.start();
      await parent.startFind();
      await parent.connect(
        NearbyPhone(
          id: baby.snapshot.babyId,
          name: 'TestPhone',
          busy: false,
          addresses: const ['127.0.0.1'],
          port: baby.snapshot.port,
        ),
      );
      await _waitUntil(clock, () => parent.snapshot.link == LinkState.live);
      clock.elapse(const Duration(seconds: 5));
      await _pump(clock, steps: 2);
      for (var i = 0; i < 8; i++) {
        nativeBaby.emit(LumaMeasured(20));
        clock.elapse(const Duration(seconds: 1));
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await _waitUntil(clock, () => baby.snapshot.nightOn);
      await _pump(clock, steps: 4);
      expect(nativeBaby.nightProcessing.where((on) => on), isNotEmpty);
      expect(nativeBaby.exposures.where((on) => on), isNotEmpty);
      final analysisBefore = nativeBaby.analysisStarts;
      final processingBefore = nativeBaby.nightProcessing.length;
      final exposureBefore = nativeBaby.exposures.length;
      nativeBaby.emit(CameraFramesStopped());
      clock.elapse(cameraDeadAfter);
      await _pump(clock, steps: 4);
      clock.elapse(cameraRetryEvery);
      await _waitUntil(
        clock,
        () =>
            capture.current != null &&
            nativeBaby.analysisStarts > analysisBefore,
      );
      await _pump(clock, steps: 6);
      expect(nativeBaby.nightProcessing.skip(processingBefore), contains(true));
      expect(nativeBaby.exposures.skip(exposureBefore), contains(true));
      final analysisAt = nativeBaby.analysisStarts;
      expect(analysisAt, greaterThan(analysisBefore));
      final processingAt = nativeBaby.nightProcessing.lastIndexOf(true);
      final exposureAt = nativeBaby.exposures.lastIndexOf(true);
      expect(processingAt, greaterThanOrEqualTo(processingBefore));
      expect(exposureAt, greaterThanOrEqualTo(exposureBefore));
    },
  );

  test('A camera that is dead again after one reopen is tried again', () async {
    final clock = FakeClock();
    final capture = FakeCapture();
    final camera = BabyCamera(
      clock: clock,
      capture: capture,
      native: FakeNative(),
    )..canReopen = () => true;
    addTearDown(() async {
      await camera.close();
    });
    await camera.ensureOpen();
    camera.onLuma();
    camera.onLoudness();
    camera.onCameraStopped();
    for (var i = 0; i < 60; i++) {
      clock.elapse(const Duration(seconds: 5));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (capture.opens > 1) camera.onCameraStopped();
    }
    expect(capture.opens, greaterThan(2));
  });

  test(
    'B a parent joining while the camera closes keeps the analysis on',
    () async {
      final clock = FakeClock();
      final capture = FakeCapture();
      final native = _AnalysisNative();
      final camera = BabyCamera(clock: clock, capture: capture, native: native)
        ..canReopen = () => true;
      addTearDown(() async {
        await camera.close();
        await native.close();
      });
      await camera.ensureOpen();
      camera.onLuma();
      camera.onLoudness();
      camera.onCameraStopped();
      final hold = Completer<void>();
      capture.holdClose = hold;
      clock.elapse(cameraDeadAfter);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final join = camera.ensureOpen();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      hold.complete();
      capture.holdClose = null;
      await join;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      for (var i = 0; i < 20; i++) {
        clock.elapse(const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(native.on, isTrue);
      expect(capture.current, isNotNull);
    },
  );

  test(
    'C a join that opens the camera after a failed restart also relinks',
    () async {
      final clock = FakeClock();
      final capture = FakeCapture();
      final native = FakeNative();
      var relinks = 0;
      final camera = BabyCamera(clock: clock, capture: capture, native: native);
      camera.canReopen = () => true;
      camera.onReopened = () async {
        relinks++;
      };
      addTearDown(() async {
        await camera.close();
        await native.close();
      });
      await camera.ensureOpen();
      camera.onLuma();
      camera.onLoudness();
      camera.onCameraStopped();
      capture.failOpens = 1;
      clock.elapse(cameraDeadAfter);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(capture.current, isNull);
      await camera.ensureOpen();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      camera.onLuma();
      camera.onLoudness();
      for (var i = 0; i < 20; i++) {
        clock.elapse(const Duration(seconds: 5));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(relinks, 1);
    },
  );

  test('pause ignores a camera stop and reports no fault', () async {
    final clock = FakeClock();
    final capture = FakeCapture();
    final camera = BabyCamera(
      clock: clock,
      capture: capture,
      native: FakeNative(),
    )..canReopen = () => true;
    addTearDown(camera.close);
    await camera.ensureOpen();
    camera.onLuma();
    camera.onLoudness();
    await camera.setPaused(true);
    expect(capture.videoTrack?.enabled, isFalse);
    camera.onCameraStopped();
    expect(camera.cameraOk, isTrue);
    final opens = capture.opens;
    clock.elapse(cameraDeadAfter);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(camera.cameraOk, isTrue);
    expect(capture.opens, opens);
  });

  test(
    'resume without a picture becomes a fault after cameraDeadAfter',
    () async {
      final clock = FakeClock();
      final capture = FakeCapture();
      final camera = BabyCamera(
        clock: clock,
        capture: capture,
        native: FakeNative(),
      );
      addTearDown(camera.close);
      await camera.ensureOpen();
      camera.onLuma();
      camera.onLoudness();
      await camera.setPaused(true);
      camera.onCameraStopped();
      await camera.setPaused(false);
      expect(camera.cameraOk, isTrue);
      clock.elapse(cameraDeadAfter);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(camera.cameraOk, isFalse);
    },
  );

  test('resume with a picture does not become a fault', () async {
    final clock = FakeClock();
    final capture = FakeCapture();
    final camera = BabyCamera(
      clock: clock,
      capture: capture,
      native: FakeNative(),
    );
    addTearDown(camera.close);
    await camera.ensureOpen();
    camera.onLuma();
    camera.onLoudness();
    await camera.setPaused(true);
    camera.onCameraStopped();
    await camera.setPaused(false);
    camera.onLuma();
    clock.elapse(cameraDeadAfter);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(camera.cameraOk, isTrue);
  });

  test('start opens the camera once and hello does not open it again', () async {
    final clock = FakeClock();
    final pairing = MediaPairing();
    final nativeBaby = FakeNative();
    final nativeParent = FakeNative();
    final capture = FakeCapture();
    final discoveryBaby = FakeDiscovery();
    final discoveryParent = FakeDiscovery();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: nativeBaby,
      discovery: discoveryBaby,
      capture: capture,
      mediaFactory: ({localStream}) =>
          pairing.baby(localStream: localStream ?? capture.current?.stream),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    final parent = ParentSessionRepositoryImpl(
      clock: clock,
      native: nativeParent,
      discovery: discoveryParent,
      mediaFactory: ({localStream}) => pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
    );
    addTearDown(() async {
      await parent.end();
      await baby.end();
      await nativeBaby.close();
      await nativeParent.close();
      await discoveryBaby.dispose();
      await discoveryParent.dispose();
    });
    await baby.start();
    await _waitUntil(clock, () => capture.opens == 1 && capture.current != null);
    expect(baby.snapshot.running, isTrue);
    await parent.startFind();
    await parent.connect(
      NearbyPhone(
        id: baby.snapshot.babyId,
        name: 'TestPhone',
        busy: false,
        addresses: const ['127.0.0.1'],
        port: baby.snapshot.port,
      ),
    );
    await _waitUntil(clock, () => parent.snapshot.link == LinkState.live);
    expect(capture.opens, 1);
  });

  test('the last parent leaves and the camera stays open with the flash off', () async {
    final clock = FakeClock();
    final pairing = MediaPairing();
    final nativeBaby = FakeNative();
    final nativeParent = FakeNative();
    final capture = FakeCapture();
    final discoveryBaby = FakeDiscovery();
    final discoveryParent = FakeDiscovery();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: nativeBaby,
      discovery: discoveryBaby,
      capture: capture,
      mediaFactory: ({localStream}) =>
          pairing.baby(localStream: localStream ?? capture.current?.stream),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    final parent = ParentSessionRepositoryImpl(
      clock: clock,
      native: nativeParent,
      discovery: discoveryParent,
      mediaFactory: ({localStream}) => pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
    );
    addTearDown(() async {
      await parent.end();
      await baby.end();
      await nativeBaby.close();
      await nativeParent.close();
      await discoveryBaby.dispose();
      await discoveryParent.dispose();
    });
    await baby.start();
    await parent.startFind();
    await parent.connect(
      NearbyPhone(
        id: baby.snapshot.babyId,
        name: 'TestPhone',
        busy: false,
        addresses: const ['127.0.0.1'],
        port: baby.snapshot.port,
      ),
    );
    await _waitUntil(clock, () => parent.snapshot.link == LinkState.live);
    await parent.setTorch(true);
    await _pump(clock, steps: 4);
    expect(baby.camera.torchOn, isTrue);
    await parent.end();
    await _waitUntil(clock, () => baby.snapshot.watching == 0);
    expect(capture.current, isNotNull);
    expect(baby.camera.torchOn, isFalse);
    expect(nativeBaby.torchLevels.last, 0);
  });

  test('a camera error at start keeps the server and is retried', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = FakeCapture()..failOpens = 1;
    final discovery = FakeDiscovery();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: native,
      discovery: discovery,
      capture: capture,
      mediaFactory: ({localStream}) => MediaPairing().baby(
        localStream: localStream ?? capture.current?.stream,
      ),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    addTearDown(() async {
      await baby.end();
      await native.close();
      await discovery.dispose();
    });
    await baby.start();
    expect(baby.snapshot.running, isTrue);
    expect(baby.snapshot.port, greaterThan(0));
    await _waitUntil(clock, () => capture.opens >= 1);
    expect(capture.current, isNull);
    expect(baby.snapshot.cameraOk, isFalse);
    clock.elapse(cameraRetryEvery);
    await _waitUntil(clock, () => capture.current != null);
    native.emit(LumaMeasured(40));
    await _pump(clock, steps: 2);
    expect(baby.snapshot.cameraOk, isTrue);
    await baby.end();
    expect(capture.current, isNull);
  });

  test('no glow and no glow brightness without a parent', () async {
    final clock = FakeClock();
    final pairing = MediaPairing();
    final nativeBaby = FakeNative();
    final nativeParent = FakeNative();
    final capture = FakeCapture();
    final discoveryBaby = FakeDiscovery();
    final discoveryParent = FakeDiscovery();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: nativeBaby,
      discovery: discoveryBaby,
      capture: capture,
      mediaFactory: ({localStream}) =>
          pairing.baby(localStream: localStream ?? capture.current?.stream),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    final parent = ParentSessionRepositoryImpl(
      clock: clock,
      native: nativeParent,
      discovery: discoveryParent,
      mediaFactory: ({localStream}) => pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
    );
    addTearDown(() async {
      await parent.end();
      await baby.end();
      await nativeBaby.close();
      await nativeParent.close();
      await discoveryBaby.dispose();
      await discoveryParent.dispose();
    });
    await baby.start();
    await _waitUntil(clock, () => capture.current != null);
    for (var i = 0; i < 12; i++) {
      nativeBaby.emit(LumaMeasured(8));
      clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(baby.snapshot.glow, isFalse);
    expect(nativeBaby.brightness, isNot(contains(glowBrightness)));
    await parent.startFind();
    await parent.connect(
      NearbyPhone(
        id: baby.snapshot.babyId,
        name: 'TestPhone',
        busy: false,
        addresses: const ['127.0.0.1'],
        port: baby.snapshot.port,
      ),
    );
    await _waitUntil(clock, () => parent.snapshot.link == LinkState.live);
    for (var i = 0; i < 12; i++) {
      nativeBaby.emit(LumaMeasured(8));
      clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    await _waitUntil(clock, () => baby.snapshot.glow);
  });

  test('the preview stream arrives before the microphone finishes', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = FakeCapture()..holdMic = Completer<void>();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: native,
      discovery: FakeDiscovery(),
      capture: capture,
      mediaFactory: ({localStream}) => MediaPairing().baby(
        localStream: localStream ?? capture.current?.stream,
      ),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    addTearDown(() async {
      final hold = capture.holdMic;
      if (hold != null && !hold.isCompleted) hold.complete();
      await baby.end();
      await native.close();
    });
    final starting = baby.start();
    await _waitUntil(clock, () => baby.previewStream != null);
    expect(capture.current, isNull);
    expect(baby.snapshot.cameraOpen, isFalse);
    capture.holdMic!.complete();
    await starting;
    expect(capture.current, isNotNull);
    expect(baby.snapshot.cameraOpen, isTrue);
  });

  test('the microphone test waits for the first picture or two seconds', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = FakeCapture();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: native,
      discovery: FakeDiscovery(),
      capture: capture,
      mediaFactory: ({localStream}) => MediaPairing().baby(
        localStream: localStream ?? capture.current?.stream,
      ),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    addTearDown(() async {
      await baby.end();
      await native.close();
    });
    await baby.start();
    await _waitUntil(clock, () => capture.current != null);
    expect(capture.listens, 0);
    baby.camera.onLuma();
    await _waitUntil(clock, () => capture.listens == 1);
    await baby.end();

    final laterClock = FakeClock();
    final laterNative = FakeNative();
    final laterCapture = FakeCapture();
    final later = BabySessionRepositoryImpl(
      clock: laterClock,
      native: laterNative,
      discovery: FakeDiscovery(),
      capture: laterCapture,
      mediaFactory: ({localStream}) => MediaPairing().baby(
        localStream: localStream ?? laterCapture.current?.stream,
      ),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    addTearDown(() async {
      await later.end();
      await laterNative.close();
    });
    await later.start();
    await _waitUntil(laterClock, () => laterCapture.current != null);
    expect(laterCapture.listens, 0);
    laterClock.elapse(const Duration(seconds: 2));
    await _waitUntil(laterClock, () => laterCapture.listens == 1);
  });

  test('the camera opens while the broadcast is still waiting', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = FakeCapture();
    final discovery = _HungBroadcast();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: native,
      discovery: discovery,
      capture: capture,
      mediaFactory: ({localStream}) => MediaPairing().baby(
        localStream: localStream ?? capture.current?.stream,
      ),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    addTearDown(() async {
      if (!discovery.hold.isCompleted) discovery.hold.complete();
      await baby.end();
      await native.close();
      await discovery.dispose();
    });
    final starting = baby.start();
    await _waitUntil(clock, () => capture.current != null);
    expect(baby.snapshot.cameraOpen, isTrue);
    expect(baby.snapshot.qr, isEmpty);
    discovery.hold.complete();
    await starting;
    expect(baby.snapshot.qr, isNotEmpty);
  });

  test('end while the start is waiting closes the camera', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = FakeCapture();
    final discovery = _HungBroadcast();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: native,
      discovery: discovery,
      capture: capture,
      mediaFactory: ({localStream}) => MediaPairing().baby(
        localStream: localStream ?? capture.current?.stream,
      ),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    addTearDown(() async {
      if (!discovery.hold.isCompleted) discovery.hold.complete();
      await baby.end();
      await native.close();
      await discovery.dispose();
    });
    final starting = baby.start();
    await _waitUntil(clock, () => capture.current != null);
    await baby.end();
    expect(capture.current, isNull);
    discovery.hold.complete();
    await starting;
    expect(capture.current, isNull);
  });

  test('notePicture forwards to capture and hello wakes deferred audio', () async {
    final clock = FakeClock();
    final pairing = MediaPairing();
    final nativeBaby = FakeNative();
    final nativeParent = FakeNative();
    final capture = FakeCapture()..holdMic = Completer<void>();
    final discoveryBaby = FakeDiscovery();
    final discoveryParent = FakeDiscovery();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: nativeBaby,
      discovery: discoveryBaby,
      capture: capture,
      mediaFactory: ({localStream}) =>
          pairing.baby(localStream: localStream ?? capture.current?.stream),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    final parent = ParentSessionRepositoryImpl(
      clock: clock,
      native: nativeParent,
      discovery: discoveryParent,
      mediaFactory: ({localStream}) => pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
    );
    addTearDown(() async {
      final hold = capture.holdMic;
      if (hold != null && !hold.isCompleted) hold.complete();
      await parent.end();
      await baby.end();
      await nativeBaby.close();
      await nativeParent.close();
      await discoveryBaby.dispose();
      await discoveryParent.dispose();
    });
    final starting = baby.start();
    await _waitUntil(clock, () => baby.previewStream != null);
    baby.notePicture();
    expect(capture.pictures, 1);

    await _waitUntil(clock, () => baby.snapshot.port > 0);
    await parent.startFind();
    final connecting = parent.connect(
      NearbyPhone(
        id: baby.snapshot.babyId,
        name: 'TestPhone',
        busy: false,
        addresses: const ['127.0.0.1'],
        port: baby.snapshot.port,
      ),
    );
    await _waitUntil(clock, () => capture.audioWakes >= 1);
    capture.holdMic!.complete();
    await starting;
    await connecting;
    await _waitUntil(clock, () => parent.snapshot.link == LinkState.live);
  });

  test('first luma refreshes flash availability if initial check missed it', () async {
    final clock = FakeClock();
    final native = FakeNative()..torchAdjustable = false;
    final capture = FakeCapture()..torchPresent = false;
    final camera = BabyCamera(clock: clock, capture: capture, native: native);
    addTearDown(() async {
      await camera.close();
      await native.close();
    });
    await camera.ensureOpen();
    expect(camera.light.hasFlash, isFalse);

    capture.torchPresent = true;
    camera.onLuma();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(camera.light.hasFlash, isTrue);
  });

  test('camera opens before keep-screen-on completes', () async {
    final clock = FakeClock();
    final native = _SlowKeepScreenOnNative();
    final capture = FakeCapture();
    final discovery = FakeDiscovery();
    final baby = BabySessionRepositoryImpl(
      clock: clock,
      native: native,
      discovery: discovery,
      capture: capture,
      mediaFactory: ({localStream}) => MediaPairing().baby(
        localStream: localStream ?? capture.current?.stream,
      ),
      cryPlatform: CryPlatform.android,
      serverFactory: (name) => SessionServer(
        addressCheck: isAllowedRemoteOrLoopback,
        deviceName: name,
      ),
    );
    addTearDown(() async {
      if (!native.hold.isCompleted) native.hold.complete();
      await baby.end();
      await native.close();
      await discovery.dispose();
    });
    final starting = baby.start();
    await _waitUntil(clock, () => capture.opens == 1);
    expect(baby.previewStream, isNotNull);
    native.hold.complete();
    await starting;
  });
}

class _SlowKeepScreenOnNative extends FakeNative {
  final hold = Completer<void>();

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    if (enabled) await hold.future;
  }
}

class _HungBroadcast extends FakeDiscovery {
  final hold = Completer<void>();

  @override
  Future<void> startBroadcast({
    required String id,
    required String name,
    required int port,
    required bool busy,
  }) => hold.future;
}

class _AnalysisNative extends FakeNative {
  var on = false;

  @override
  Future<void> startAnalysis({
    required String videoTrackId,
    required String audioTrackId,
  }) async {
    on = true;
    await super.startAnalysis(
      videoTrackId: videoTrackId,
      audioTrackId: audioTrackId,
    );
  }

  @override
  Future<void> stopAnalysis() async {
    on = false;
  }
}
