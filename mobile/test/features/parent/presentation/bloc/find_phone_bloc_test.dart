import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_event.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_state.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';

import '../../../../session_fakes.dart';

const _phone = NearbyPhone(
  id: 'baby-phone-id-0001',
  name: 'Baby',
  busy: false,
  addresses: ['127.0.0.1'],
  port: 9,
);

void main() {
  late _FakeSession session;
  late FakeDiscovery discovery;

  setUp(() {
    session = _FakeSession();
    discovery = FakeDiscovery();
  });

  blocTest<FindPhoneBloc, FindPhoneState>(
    'connect succeeds and stays connecting until the live view takes over',
    build: () => FindPhoneBloc(session: session, discovery: discovery),
    act: (bloc) async {
      bloc.add(const FindPhoneEvent.started());
      await Future<void>.delayed(Duration.zero);
      discovery.current = const [_phone];
      session.phonesNow.add(const [_phone]);
      await Future<void>.delayed(Duration.zero);
      bloc.add(const FindPhoneEvent.connectPressed(phone: _phone));
      await Future<void>.delayed(Duration.zero);
      session.setPhase(ParentPhase.live);
    },
    expect: () => [
      const FindPhoneState.searching(),
      const FindPhoneState.nearby(phones: [_phone]),
      const FindPhoneState.connecting(phone: _phone),
    ],
  );

  blocTest<FindPhoneBloc, FindPhoneState>(
    'connect failure shows unreachable',
    build: () => FindPhoneBloc(session: session, discovery: discovery),
    act: (bloc) async {
      session.failConnect = true;
      bloc.add(const FindPhoneEvent.started());
      await Future<void>.delayed(Duration.zero);
      bloc.add(const FindPhoneEvent.connectPressed(phone: _phone));
    },
    expect: () => [
      const FindPhoneState.searching(),
      const FindPhoneState.connecting(phone: _phone),
      const FindPhoneState.unreachable(phone: _phone),
    ],
  );

  blocTest<FindPhoneBloc, FindPhoneState>(
    'retry from unreachable goes through connecting',
    build: () => FindPhoneBloc(session: session, discovery: discovery),
    act: (bloc) async {
      session.failConnect = true;
      discovery.current = const [_phone];
      bloc.add(const FindPhoneEvent.started());
      await Future<void>.delayed(Duration.zero);
      session.phonesNow.add(const [_phone]);
      await Future<void>.delayed(Duration.zero);
      bloc.add(const FindPhoneEvent.connectPressed(phone: _phone));
      await Future<void>.delayed(Duration.zero);
      session.failConnect = false;
      bloc.add(const FindPhoneEvent.retryPressed());
    },
    expect: () => [
      const FindPhoneState.nearby(phones: [_phone]),
      const FindPhoneState.connecting(phone: _phone),
      const FindPhoneState.unreachable(phone: _phone),
      const FindPhoneState.connecting(phone: _phone),
    ],
  );
}

class _FakeSession implements ParentSessionRepository {
  final _snapshots = StreamController<ParentSessionSnapshot>.broadcast();
  final phonesNow = StreamController<List<NearbyPhone>>.broadcast();
  ParentSessionSnapshot _snapshot = ParentSessionSnapshot.idle;
  var failConnect = false;
  final _level = ValueNotifier<double>(0);

  void setPhase(ParentPhase phase) {
    _snapshot = ParentSessionSnapshot(
      phase: phase,
      link: phase == ParentPhase.live ? LinkState.live : LinkState.connecting,
      endReason: null,
      faults: const [],
      sirenNeeded: false,
      crying: false,
      battery: null,
      charging: false,
      torch: _snapshot.torch,
      nightOn: false,
      nightAuto: true,
      soundOn: true,
      timer: Duration.zero,
      events: const [],
      minutes: const [],
      sessionId: null,
      remoteStream: null,
    );
    _snapshots.add(_snapshot);
  }

  @override
  Stream<ParentSessionSnapshot> get snapshots => _snapshots.stream;

  @override
  ParentSessionSnapshot get snapshot => _snapshot;

  @override
  ValueListenable<double> get level => _level;

  @override
  Stream<List<NearbyPhone>> get phones => phonesNow.stream;

  @override
  Future<void> startFind() async {}

  @override
  Future<void> connect(NearbyPhone phone) async {
    setPhase(failConnect ? ParentPhase.unreachable : ParentPhase.connecting);
  }

  @override
  Future<void> setTorch(bool on) async {}

  @override
  Future<void> setNight(bool on) async {}

  @override
  Future<void> setSound(bool on) async {}

  @override
  Future<void> applySettings() async {}

  @override
  Future<void> stopAlarm() async {}

  @override
  Future<void> attachWindow({
    required String remoteTrackId,
    required bool autoEnter,
    required int width,
    required int height,
  }) async {}

  @override
  Future<void> setWindowRimLost(bool lost) async {}

  @override
  void setAppInFront(bool inFront) {}

  @override
  Future<void> end() async {
    await _snapshots.close();
    await phonesNow.close();
  }
}
