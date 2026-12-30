import 'dart:async';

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
import 'package:nunu/features/session/domain/peer_message.dart';
import 'package:nunu/features/session/domain/session_message.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

bool _loopbackHost(String host) =>
    host == '127.0.0.1' || isAllowedConnectHost(host);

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

class _BatteryNative extends FakeNative {
  @override
  Future<void> watchBattery(bool enabled) async {
    if (enabled) {
      emit(BatteryChanged(level: 0.64, charging: false));
    }
  }
}

class _Harness {
  _Harness({FakeNative? babyNative}) {
    clock = FakeClock();
    pairing = MediaPairing();
    nativeBaby = babyNative ?? FakeNative();
    nativeParent = FakeNative();
    capture = FakeCapture();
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
  test('battery sent as watch starts reaches the parent status', () async {
    final harness = _Harness(babyNative: _BatteryNative());
    addTearDown(harness.dispose);
    await harness.connect();
    await _waitUntil(harness.clock, () => harness.parent.snapshot.battery != null);
    expect(harness.parent.snapshot.battery, 0.64);
  });

  test('bye then end is a clean baby end with no siren', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.server.send(harness.sockets.last, const SessionMessage.bye());
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.phase == ParentPhase.ended,
    );
    expect(harness.parent.snapshot.endReason, ParentEndReason.babyEnd);
    await harness.baby.parents.all.first.send(const PeerMessage.end());
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(harness.parent.snapshot.endReason, ParentEndReason.babyEnd);
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
    expect(harness.nativeParent.plays, isNot(contains(NunuSound.siren)));
  });

  test('end then bye is a clean baby end with no siren', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.baby.parents.all.first.send(const PeerMessage.end());
    await _waitUntil(
      harness.clock,
      () => harness.parent.snapshot.phase == ParentPhase.ended,
    );
    expect(harness.parent.snapshot.endReason, ParentEndReason.babyEnd);
    await harness.server.send(harness.sockets.last, const SessionMessage.bye());
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(harness.parent.snapshot.endReason, ParentEndReason.babyEnd);
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
    expect(harness.nativeParent.plays, isNot(contains(NunuSound.siren)));
  });
}
