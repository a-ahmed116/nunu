import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

bool loopbackHost(String host) =>
    host == '127.0.0.1' || isAllowedConnectHost(host);

Future<void> pumpClock(FakeClock clock, {int steps = 40}) async {
  for (var i = 0; i < steps; i++) {
    clock.elapse(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 15));
  }
}

Future<void> waitUntil(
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

class SessionHarness {
  SessionHarness({
    Duration captureDelay = Duration.zero,
    Duration parentOpenDelay = Duration.zero,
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
        return SessionClient(hostCheck: loopbackHost);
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
    await waitUntil(clock, () => parent.snapshot.link == LinkState.live);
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

