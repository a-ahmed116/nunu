import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/domain/baby_session_repository.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_bloc.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_event.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_state.dart';

import '../../../../fake_clock.dart';

void main() {
  late _FakeBaby session;
  late FakeClock clock;

  setUp(() {
    session = _FakeBaby();
    clock = FakeClock();
  });

  blocTest<BabyBloc, BabyState>(
    'a parent joining opens live',
    build: () => BabyBloc(session: session, clock: clock),
    act: (bloc) async {
      bloc.add(const BabyEvent.started());
      await Future<void>.delayed(Duration.zero);
      session.push(watching: 1);
    },
    expect: () => [
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.waiting),
      isA<BabyState>()
          .having((s) => s.phase, 'phase', BabyPhase.live)
          .having((s) => s.watcherCount, 'watchers', 1),
    ],
  );

  blocTest<BabyBloc, BabyState>(
    'a preview while the microphone is pending gives a new state',
    build: () => BabyBloc(session: session, clock: clock),
    act: (bloc) async {
      bloc.add(const BabyEvent.started());
      await Future<void>.delayed(Duration.zero);
      session.push(watching: 0, previewReady: true);
    },
    expect: () => [
      isA<BabyState>()
          .having((s) => s.previewReady, 'previewReady', isFalse)
          .having((s) => s.cameraOpen, 'cameraOpen', isFalse),
      isA<BabyState>()
          .having((s) => s.previewReady, 'previewReady', isTrue)
          .having((s) => s.cameraOpen, 'cameraOpen', isFalse),
    ],
  );

  blocTest<BabyBloc, BabyState>(
    'the state changes when the camera opens',
    build: () => BabyBloc(session: session, clock: clock),
    act: (bloc) async {
      bloc.add(const BabyEvent.started());
      await Future<void>.delayed(Duration.zero);
      session.push(watching: 0, cameraOpen: true);
    },
    expect: () => [
      isA<BabyState>().having((s) => s.cameraOpen, 'cameraOpen', isFalse),
      isA<BabyState>().having((s) => s.cameraOpen, 'cameraOpen', isTrue),
    ],
  );

  blocTest<BabyBloc, BabyState>(
    'media refusal shows blocked',
    build: () => BabyBloc(session: session, clock: clock),
    act: (bloc) async {
      session.fault = BabyStartFault.media;
      bloc.add(const BabyEvent.started());
    },
    expect: () => [
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.blocked),
    ],
  );

  test('closing the bloc ends the session and ending twice is safe', () async {
    final bloc = BabyBloc(session: session, clock: clock);
    bloc.add(const BabyEvent.started());
    await Future<void>.delayed(Duration.zero);
    await bloc.close();
    await session.end();
    expect(session.ended, 2);
    expect(session.snapshot.running, isFalse);
  });

  blocTest<BabyBloc, BabyState>(
    'after 30 s the baby dims and a tap brings live back',
    build: () => BabyBloc(session: session, clock: clock),
    act: (bloc) async {
      bloc.add(const BabyEvent.started());
      await Future<void>.delayed(Duration.zero);
      session.push(watching: 1);
      await Future<void>.delayed(Duration.zero);
      clock.elapse(const Duration(seconds: 30));
      await Future<void>.delayed(Duration.zero);
      bloc.add(const BabyEvent.tapped());
    },
    expect: () => [
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.waiting),
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.live),
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.live),
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.dim),
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.live),
    ],
  );

  test('setDimmed is true once on dim and false once on tap', () async {
    final bloc = BabyBloc(session: session, clock: clock);
    bloc.add(const BabyEvent.started());
    await Future<void>.delayed(Duration.zero);
    session.push(watching: 1);
    await Future<void>.delayed(Duration.zero);
    clock.elapse(const Duration(seconds: 30));
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.phase, BabyPhase.dim);
    expect(session.dimmed, [true]);
    bloc.add(const BabyEvent.tapped());
    await Future<void>.delayed(Duration.zero);
    expect(bloc.state.phase, BabyPhase.live);
    expect(session.dimmed, [true, false]);
    await bloc.close();
  });

  test('a failed start retries every 3 s until it works', () async {
    session.failStarts = 2;
    final bloc = BabyBloc(session: session, clock: clock);
    bloc.add(const BabyEvent.started());
    await Future<void>.delayed(Duration.zero);
    expect(session.starts, 1);
    expect(bloc.state.phase, BabyPhase.waiting);
    clock.elapse(const Duration(seconds: 3));
    await Future<void>.delayed(Duration.zero);
    expect(session.starts, 2);
    clock.elapse(const Duration(seconds: 3));
    await Future<void>.delayed(Duration.zero);
    expect(session.starts, 3);
    expect(session.snapshot.running, isTrue);
    await bloc.close();
  });

  blocTest<BabyBloc, BabyState>(
    'a silent mic shows the warning and skip does not bring it back',
    build: () => BabyBloc(session: session, clock: clock),
    act: (bloc) async {
      bloc.add(const BabyEvent.started());
      await Future<void>.delayed(Duration.zero);
      session.pushMic(BabyMic.silent);
      await Future<void>.delayed(Duration.zero);
      bloc.add(const BabyEvent.micSkipped());
      await Future<void>.delayed(Duration.zero);
      session.pushMic(BabyMic.silent);
      await Future<void>.delayed(Duration.zero);
    },
    skip: 1,
    expect: () => [
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.noMic),
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.waiting),
    ],
  );

  blocTest<BabyBloc, BabyState>(
    'retry checks again and goes to waiting',
    build: () => BabyBloc(session: session, clock: clock),
    act: (bloc) async {
      bloc.add(const BabyEvent.started());
      await Future<void>.delayed(Duration.zero);
      session.pushMic(BabyMic.silent);
      await Future<void>.delayed(Duration.zero);
      bloc.add(const BabyEvent.micRetried());
      await Future<void>.delayed(const Duration(milliseconds: 5));
    },
    skip: 1,
    expect: () => [
      isA<BabyState>().having((s) => s.phase, 'phase', BabyPhase.noMic),
      isA<BabyState>()
          .having((s) => s.phase, 'phase', BabyPhase.waiting)
          .having((s) => s.mic, 'mic', BabyMic.checking),
      isA<BabyState>().having((s) => s.mic, 'mic', BabyMic.ok),
    ],
    verify: (_) => expect(session.retries, 1),
  );
}

class _FakeBaby implements BabySessionRepository {
  final _snapshots = StreamController<BabySessionSnapshot>.broadcast();
  BabySessionSnapshot _snapshot = BabySessionSnapshot.idle;
  BabyStartFault? fault;
  var ended = 0;
  var starts = 0;
  var failStarts = 0;
  final dimmed = <bool>[];

  @override
  void setDimmed(bool value) => dimmed.add(value);

  @override
  void setInFront(bool inFront) {}

  void push({
    required int watching,
    bool cameraOpen = false,
    bool previewReady = false,
  }) {
    _snapshot = BabySessionSnapshot(
      running: true,
      watching: watching,
      held: 0,
      glow: false,
      nightOn: false,
      torchOn: false,
      cameraOpen: cameraOpen,
      previewReady: previewReady,
      port: 9,
      babyId: 'baby',
      qr: 'qr',
    );
    _snapshots.add(_snapshot);
  }

  @override
  Stream<BabySessionSnapshot> get snapshots => _snapshots.stream;

  @override
  BabySessionSnapshot get snapshot => _snapshot;

  @override
  Object? get previewStream => null;

  @override
  void notePicture() {}

  @override
  Future<void> start() async {
    starts += 1;
    if (failStarts > 0) {
      failStarts -= 1;
      throw StateError('start');
    }
    if (fault != null) {
      _snapshot = BabySessionSnapshot(
        running: false,
        watching: 0,
        held: 0,
        glow: false,
        nightOn: false,
        torchOn: false,
        port: 0,
        babyId: '',
        qr: '',
        startFault: fault,
      );
      _snapshots.add(_snapshot);
      return;
    }
    _snapshot = const BabySessionSnapshot(
      running: true,
      watching: 0,
      held: 0,
      glow: false,
      nightOn: false,
      torchOn: false,
      port: 9,
      babyId: 'baby',
      qr: 'qr',
    );
    _snapshots.add(_snapshot);
  }

  var retries = 0;

  void pushMic(BabyMic mic) {
    _snapshot = BabySessionSnapshot(
      running: true,
      watching: 0,
      held: 0,
      glow: false,
      nightOn: false,
      torchOn: false,
      cameraOpen: true,
      mic: mic,
      port: 9,
      babyId: 'baby',
      qr: 'qr',
    );
    _snapshots.add(_snapshot);
  }

  @override
  Future<void> retryMic() async {
    retries += 1;
    pushMic(BabyMic.checking);
    await Future<void>.delayed(Duration.zero);
    pushMic(BabyMic.ok);
  }

  @override
  Future<void> end() async {
    ended += 1;
    _snapshot = BabySessionSnapshot.idle;
  }
}
