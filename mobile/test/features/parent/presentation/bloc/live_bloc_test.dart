import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/live_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/live_event.dart';
import 'package:nunu/features/parent/presentation/bloc/live_state.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/torch_state.dart';

import '../../../../fake_clock.dart';

void main() {
  late _FakeSession session;
  late FakeClock clock;

  setUp(() {
    session = _FakeSession();
    clock = FakeClock();
  });

  blocTest<LiveBloc, LiveState>(
    'a live quiet session shows quiet with controls',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) {
      session.push(phase: ParentPhase.live, link: LinkState.live);
      bloc.add(const LiveEvent.started());
    },
    expect: () => [
      isA<LiveState>()
          .having((s) => s.status, 'status', LiveStatus.quiet)
          .having((s) => s.controlsVisible, 'controls', isTrue),
    ],
  );

  blocTest<LiveBloc, LiveState>(
    'a lost link shows lost and the alarm',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) {
      bloc.add(const LiveEvent.started());
      session.push(
        phase: ParentPhase.live,
        link: LinkState.lost,
        faults: const [FaultKind.lost],
        siren: true,
      );
    },
    expect: () => [
      isA<LiveState>()
          .having((s) => s.status, 'status', LiveStatus.lost)
          .having((s) => s.alarmOn, 'alarm', isTrue)
          .having((s) => s.controlsVisible, 'controls', isTrue),
    ],
  );

  test('closing the live bloc ends the session', () async {
    final bloc = LiveBloc(session: session, clock: clock);
    bloc.add(const LiveEvent.started());
    await Future<void>.delayed(Duration.zero);
    await bloc.close();
    await session.end();
    expect(session.ended, 2);
  });

  test('E baby end reaches the live screen', () async {
    final bloc = LiveBloc(session: session, clock: clock);
    session.push(phase: ParentPhase.live, link: LinkState.live);
    bloc.add(const LiveEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final before = bloc.state;
    session.push(
      phase: ParentPhase.ended,
      link: LinkState.live,
      reason: ParentEndReason.babyEnd,
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(bloc.state, isNot(before));
    await bloc.close();
  });

  blocTest<LiveBloc, LiveState>(
    'stop alarm asks the session to silence it',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) async {
      bloc.add(const LiveEvent.started());
      bloc.add(const LiveEvent.alarmStopped());
      await Future<void>.delayed(Duration.zero);
    },
    verify: (_) => expect(session.alarmStops, 1),
  );
}

class _FakeSession implements ParentSessionRepository {
  final _snapshots = StreamController<ParentSessionSnapshot>.broadcast();
  ParentSessionSnapshot _snapshot = ParentSessionSnapshot.idle;
  final _level = ValueNotifier<double>(0);
  var alarmStops = 0;
  var ended = 0;

  void push({
    required ParentPhase phase,
    required LinkState link,
    List<FaultKind> faults = const [],
    bool siren = false,
    ParentEndReason? reason,
  }) {
    _snapshot = ParentSessionSnapshot(
      phase: phase,
      link: link,
      endReason: reason,
      faults: faults,
      sirenNeeded: siren,
      crying: false,
      battery: 0.8,
      charging: false,
      torch: TorchState.off,
      nightOn: false,
      nightAuto: true,
      soundOn: true,
      timer: const Duration(seconds: 3),
      events: const [],
      minutes: const [],
      sessionId: 's',
      remoteStream: 'stream',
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
  Stream<List<NearbyPhone>> get phones => const Stream.empty();

  @override
  Future<void> startFind() async {}

  @override
  Future<void> stopFind() async {}

  @override
  Future<void> connect(NearbyPhone phone) async {}

  @override
  Future<void> setTorch(bool on) async {}

  @override
  Future<void> setNight(bool on) async {}

  @override
  Future<void> setSound(bool on) async {}

  @override
  Future<void> applySettings() async {}

  @override
  Future<void> stopAlarm() async {
    alarmStops += 1;
  }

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
  }
}
