import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_event.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_state.dart';
import 'package:nunu/features/session/domain/discovery_fault.dart';
import 'package:nunu/features/session/domain/join_target.dart';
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

  test('A moving to live must not end the session', () async {
    final bloc = FindPhoneBloc(session: session, discovery: discovery);
    bloc.add(const FindPhoneEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    bloc.add(const FindPhoneEvent.connectPressed(phone: _phone));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    session.setPhase(ParentPhase.live);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await bloc.close();
    expect(session.ended, 0);
  });

  test('B full must not stay connecting', () async {
    session.failReason = ParentEndReason.full;
    final bloc = FindPhoneBloc(session: session, discovery: discovery);
    bloc.add(const FindPhoneEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    bloc.add(const FindPhoneEvent.connectPressed(phone: _phone));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(bloc.state, isNot(isA<FindPhoneConnecting>()));
    await bloc.close();
  });

  test('C retry after QR connects again', () async {
    session.failConnect = true;
    final bloc = FindPhoneBloc(session: session, discovery: discovery);
    bloc.add(const FindPhoneEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    bloc.add(
      const FindPhoneEvent.scanJoined(
        target: JoinTarget(
          id: 'baby-phone-id-0001',
          name: 'Baby',
          addresses: ['127.0.0.1'],
          port: 9,
        ),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    bloc.add(const FindPhoneEvent.retryPressed());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(session.connects, 2);
    await bloc.close();
  });

  test('F retry after blocked network searches again', () async {
    discovery.fault = DiscoveryFault.policyDenied;
    final bloc = FindPhoneBloc(session: session, discovery: discovery);
    bloc.add(const FindPhoneEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    discovery.fault = null;
    bloc.add(const FindPhoneEvent.retryPressed());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(session.finds, 2);
    await bloc.close();
  });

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
  ParentEndReason? failReason;
  var ended = 0;
  var finds = 0;
  var connects = 0;
  final _level = ValueNotifier<double>(0);

  void setPhase(ParentPhase phase, {ParentEndReason? reason}) {
    _snapshot = ParentSessionSnapshot(
      phase: phase,
      link: phase == ParentPhase.live ? LinkState.live : LinkState.connecting,
      endReason: reason,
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
  Future<void> startFind() async {
    finds += 1;
  }

  @override
  Future<void> stopFind() async {}

  @override
  Future<void> connect(NearbyPhone phone) async {
    connects += 1;
    if (failReason != null) {
      setPhase(ParentPhase.ended, reason: failReason);
      return;
    }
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
    ended += 1;
    if (!_snapshots.isClosed) await _snapshots.close();
    if (!phonesNow.isClosed) await phonesNow.close();
  }
}
