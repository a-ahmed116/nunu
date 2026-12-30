import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/features/baby/data/baby_session_repository_impl.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/parent/data/parent_session_repository_impl.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../session_fakes.dart';

bool _loopbackHost(String host) =>
    host == '127.0.0.1' || isAllowedConnectHost(host);

Future<void> _waitUntil(
  bool Function() ready, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }
}

class _Harness {
  _Harness() {
    pairing = MediaPairing();
    nativeBaby = FakeNative();
    nativeParent = FakeNative();
    capture = FakeCapture();
    discoveryBaby = FakeDiscovery();
    discoveryParent = FakeDiscovery();
    alerts = FakeAlerts();
    baby = BabySessionRepositoryImpl(
      clock: const SystemClock(),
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
      clock: const SystemClock(),
      native: nativeParent,
      discovery: discoveryParent,
      mediaFactory: ({localStream}) => pairing.parent(),
      alerts: alerts,
      clientFactory: () => SessionClient(hostCheck: _loopbackHost),
      settings: AppSettings.defaults(),
    );
  }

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
    await _waitUntil(() => parent.snapshot.link == LinkState.live);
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
  test('ending twice is safe', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.parent.end();
    await harness.parent.end();
    await harness.baby.end();
    await harness.baby.end();
    expect(harness.parent.snapshot.connecting, isFalse);
    expect(harness.baby.snapshot.running, isFalse);
  });

  test('ending while connecting is safe', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.baby.start();
    await harness.parent.startFind();
    final connecting = harness.parent.connect(harness.phone);
    await harness.parent.end();
    await connecting;
    await harness.baby.end();
    expect(harness.parent.snapshot.connecting, isFalse);
  });

  test('ending during an ICE restart is safe', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    expect(harness.baby.snapshot.watching, 1);
    harness.pairing.babies.last.failIce();
    harness.pairing.parents.last.failIce();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await harness.parent.end();
    await harness.baby.end();
    expect(harness.baby.snapshot.running, isFalse);
  });

  test('cry start and end are logged; alerts use the limiter', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    for (var i = 0; i < 16; i++) {
      harness.nativeBaby.emit(CryMeasured(0.8));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    await _waitUntil(
      () => harness.parent.snapshot.events.isNotEmpty,
      timeout: const Duration(seconds: 12),
    );
    expect(harness.parent.snapshot.events.first.lengthMs, isNull);
    expect(harness.nativeParent.plays, contains(NunuSound.chime));
    final plays = harness.nativeParent.plays.length;
    await Future<void>.delayed(const Duration(seconds: 6));
    await _waitUntil(
      () =>
          harness.parent.snapshot.events.any((event) => event.lengthMs != null),
      timeout: const Duration(seconds: 12),
    );
    expect(harness.nativeParent.plays.length, plays);
  });

  test('clean baby end does not raise the siren', () async {
    final harness = _Harness();
    addTearDown(harness.dispose);
    await harness.connect();
    await harness.baby.end();
    await _waitUntil(() => harness.parent.snapshot.endedClean);
    expect(harness.parent.snapshot.sirenNeeded, isFalse);
    expect(harness.nativeParent.plays, isNot(contains(NunuSound.siren)));
  });
}
