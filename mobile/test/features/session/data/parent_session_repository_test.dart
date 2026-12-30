import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/session_message.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../session_fakes.dart';
import 'session_repository_harness.dart';

void main() {
  test('silence on a live link raises the siren', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.pairing.babies.last.close();
    harness.clock.elapse(const Duration(seconds: 13));
    await pumpClock(harness.clock, steps: 4);
    expect(harness.parent.snapshot.sirenNeeded, isTrue);
    expect(harness.nativeParent.plays, contains(NunuSound.siren));
  });

  test('a socket that never offers becomes unreachable after 15 s', () async {
    final harness = SessionHarness();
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
    await pumpClock(harness.clock, steps: 4);
    expect(harness.parent.snapshot.phase, ParentPhase.unreachable);
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
  });

  test('declined ended after live is a fault, not a clean end', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.baby.end();
    await waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.phase == ParentPhase.ended ||
          harness.parent.snapshot.sirenNeeded,
    );
    expect(harness.parent.snapshot.endedClean, isTrue);
    final again = SessionHarness();
    addTearDown(again.dispose);
    await again.connect();
    again.parent.connection.sessionId = 'missing-session-id';
    await again.dropFromServer();
    await waitUntil(again.clock, () => again.parent.snapshot.sirenNeeded);
    expect(again.parent.snapshot.endedClean, isFalse);
    expect(again.parent.snapshot.sirenNeeded, isTrue);
  });

  test('reconnect waits for the previous attempt to finish', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    final opens = harness.clientOpens;
    await harness.dropFromServer();
    await pumpClock(harness.clock, steps: 2);
    harness.clock.elapse(const Duration(seconds: 2));
    await waitUntil(
      harness.clock,
      () => harness.parent.connection.client?.isOpen == true,
    );
    expect(harness.clientOpens, opens + 1);
    harness.clock.elapse(const Duration(seconds: 2));
    await pumpClock(harness.clock, steps: 4);
    expect(harness.clientOpens, opens + 1);
  });

  test('a short socket drop keeps the live picture', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    final babies = harness.pairing.babies.length;
    final parents = harness.pairing.parents.length;
    await harness.dropFromServer();
    await pumpClock(harness.clock, steps: 2);
    expect(harness.parent.connection.client?.isOpen, isNot(true));
    harness.clock.elapse(const Duration(seconds: 2));
    await waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.link == LinkState.live &&
          harness.parent.connection.client?.isOpen == true &&
          harness.pairing.parents.last.channelOpen,
    );
    expect(harness.pairing.babies.length, babies);
    expect(harness.pairing.parents.length, parents);
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
  });

  test('declined full after live is a fault with siren', () async {
    final harness = SessionHarness();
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
        clientFactory: () => SessionClient(hostCheck: loopbackHost),
      );
      extras.add(extra);
      addTearDown(extra.end);
      await extra.startFind();
      await extra.connect(harness.phone);
    }
    await waitUntil(harness.clock, () => harness.baby.snapshot.watching == 3);
    await harness.dropFromServer();
    final replacement = ParentSessionRepositoryImpl(
      clock: harness.clock,
      native: FakeNative(),
      discovery: FakeDiscovery(),
      mediaFactory: ({localStream}) => harness.pairing.parent(),
      alerts: FakeAlerts(),
      clientFactory: () => SessionClient(hostCheck: loopbackHost),
    );
    addTearDown(replacement.end);
    await replacement.startFind();
    await replacement.connect(harness.phone);
    await waitUntil(harness.clock, () => harness.parent.snapshot.sirenNeeded);
    expect(harness.parent.snapshot.endedClean, isFalse);
  });

  test('status continues while the data channel stays open', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.connection.client?.close();
    harness.nativeBaby.emit(BatteryChanged(level: 0.5, charging: false));
    harness.clock.elapse(const Duration(seconds: 2));
    await pumpClock(harness.clock, steps: 6);
    expect(harness.parent.snapshot.battery, 0.5);
  });

  test('ending twice is safe', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.end();
    await harness.parent.end();
    await harness.baby.end();
    await harness.baby.end();
    expect(harness.baby.snapshot.running, isFalse);
  });

  test('ending while connecting is safe', () async {
    final harness = SessionHarness();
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
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.pairing.babies.last.failIce();
    harness.pairing.parents.last.failIce();
    await pumpClock(harness.clock, steps: 4);
    await harness.parent.end();
    await harness.baby.end();
    expect(harness.baby.snapshot.running, isFalse);
  });

  test('a closed baby channel rebuilds both peers', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.pairing.babies.last.closeChannel();
    await harness.dropFromServer();
    await pumpClock(harness.clock, steps: 2);
    harness.clock.elapse(const Duration(seconds: 2));
    await waitUntil(
      harness.clock,
      () => harness.parent.connection.client?.isOpen == true,
    );
    harness.clock.elapse(const Duration(seconds: 3));
    await waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.link == LinkState.live &&
          harness.pairing.parents.last.channelOpen &&
          harness.pairing.babies.last.channelOpen &&
          harness.pairing.parents.length == harness.pairing.babies.length,
    );
    expect(harness.pairing.parents.length, harness.pairing.babies.length);
  });

  test('end during the opening leaves no open media', () async {
    final harness = SessionHarness(parentOpenDelay: const Duration(milliseconds: 80));
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await waitUntil(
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
      final harness = SessionHarness();
      addTearDown(harness.dispose);
      await harness.connect();
      harness.pairing.parents.last.failIce();
      harness.pairing.babies.last.closeChannel();
      await harness.dropFromServer();
      await pumpClock(harness.clock, steps: 2);
      harness.clock.elapse(const Duration(seconds: 2));
      await waitUntil(
        harness.clock,
        () => harness.parent.connection.client?.isOpen == true,
      );
      harness.clock.elapse(const Duration(seconds: 3));
      await waitUntil(
        harness.clock,
        () =>
            harness.parent.snapshot.link == LinkState.live &&
            harness.pairing.parents.last.channelOpen &&
            harness.pairing.babies.last.channelOpen,
      );
      expect(harness.pairing.parents.last.hadOffer, isTrue);
    },
  );

  test('a live parent sees a stopped camera after 5 s', () async {
    final harness = SessionHarness();
    addTearDown(harness.dispose);
    await harness.connect();
    harness.nativeBaby.emit(CameraFramesStopped());
    harness.nativeBaby.emit(MicSamplesStopped());
    harness.clock.elapse(const Duration(seconds: 5));
    await waitUntil(
      harness.clock,
      () =>
          harness.parent.snapshot.faults.contains(FaultKind.camera) &&
          harness.parent.snapshot.faults.contains(FaultKind.mic),
    );
    expect(harness.parent.snapshot.faults, contains(FaultKind.camera));
    expect(harness.parent.snapshot.faults, contains(FaultKind.mic));
  });
}
