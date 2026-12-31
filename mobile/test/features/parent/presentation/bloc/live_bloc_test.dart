import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/live_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/live_event.dart';
import 'package:nunu/features/parent/presentation/bloc/live_state.dart';
import 'package:nunu/features/session/domain/event_kind.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/night_event.dart';

import '../../../../fake_clock.dart';
import '../../../../parent_session_fake.dart';

void main() {
  late FakeParentSession session;
  late FakeClock clock;

  setUp(() {
    session = FakeParentSession();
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
          .having((s) => s.pictureShown, 'picture', isFalse)
          .having((s) => s.controlsVisible, 'controls', isTrue),
    ],
  );

  blocTest<LiveBloc, LiveState>(
    'the first frame shows the picture and a new stream hides it',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) async {
      session.push(phase: ParentPhase.live, link: LinkState.live);
      bloc.add(const LiveEvent.started());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      bloc.add(const LiveEvent.firstFrame());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      session.push(
        phase: ParentPhase.live,
        link: LinkState.live,
        remoteStream: 'stream-2',
      );
    },
    expect: () => [
      isA<LiveState>().having((s) => s.pictureShown, 'picture', isFalse),
      isA<LiveState>().having((s) => s.pictureShown, 'picture', isTrue),
      isA<LiveState>().having((s) => s.pictureShown, 'picture', isFalse),
    ],
  );

  blocTest<LiveBloc, LiveState>(
    'crying before the first frame stays crying',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) {
      session.push(phase: ParentPhase.live, link: LinkState.live, crying: true);
      bloc.add(const LiveEvent.started());
    },
    expect: () => [
      isA<LiveState>()
          .having((s) => s.status, 'status', LiveStatus.crying)
          .having((s) => s.pictureShown, 'picture', isFalse),
    ],
  );

  test('end during a fault opens the end question', () async {
    final bloc = LiveBloc(session: session, clock: clock);
    session.push(
      phase: ParentPhase.live,
      link: LinkState.lost,
      faults: const [FaultKind.lost],
    );
    bloc.add(const LiveEvent.started());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    bloc.add(const LiveEvent.endPressed());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(bloc.state.status, LiveStatus.lost);
    expect(bloc.state.overlay, LiveOverlay.confirm);
    await bloc.close();
  });

  test('a new fault closes the night log and leaves the end question', () async {
    final bloc = LiveBloc(session: session, clock: clock);
    session.push(phase: ParentPhase.live, link: LinkState.live);
    bloc.add(const LiveEvent.started());
    bloc.add(const LiveEvent.sheetOpened());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    session.push(
      phase: ParentPhase.live,
      link: LinkState.lost,
      faults: const [FaultKind.lost],
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(bloc.state.overlay, LiveOverlay.none);
    bloc.add(const LiveEvent.endPressed());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    session.push(
      phase: ParentPhase.live,
      link: LinkState.lost,
      faults: const [FaultKind.lost, FaultKind.camera],
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(bloc.state.overlay, LiveOverlay.confirm);
    await bloc.close();
  });

  blocTest<LiveBloc, LiveState>(
    'a paused baby shows video paused and no fault',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) {
      session.push(
        phase: ParentPhase.live,
        link: LinkState.live,
        videoPaused: true,
      );
      bloc.add(const LiveEvent.started());
    },
    expect: () => [
      isA<LiveState>()
          .having((s) => s.status, 'status', LiveStatus.videoPaused),
    ],
  );

  blocTest<LiveBloc, LiveState>(
    'crying wins over a paused video',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) {
      session.push(
        phase: ParentPhase.live,
        link: LinkState.live,
        crying: true,
        videoPaused: true,
      );
      bloc.add(const LiveEvent.started());
    },
    expect: () => [
      isA<LiveState>()
          .having((s) => s.status, 'status', LiveStatus.crying),
    ],
  );

  blocTest<LiveBloc, LiveState>(
    'a lost link shows lost with the controls',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) {
      bloc.add(const LiveEvent.started());
      session.push(
        phase: ParentPhase.live,
        link: LinkState.lost,
        faults: const [FaultKind.lost],
      );
    },
    expect: () => [
      isA<LiveState>()
          .having((s) => s.status, 'status', LiveStatus.lost)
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

  test(
    'an event seen on the sheet does not light the dot after close',
    () async {
      final bloc = LiveBloc(session: session, clock: clock);
      session.push(phase: ParentPhase.live, link: LinkState.live);
      bloc.add(const LiveEvent.started());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      bloc.add(const LiveEvent.sheetOpened());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final event = NightEvent(
        id: 1,
        kind: EventKind.cry,
        at: DateTime.utc(2026, 1, 1),
      );
      session.push(
        phase: ParentPhase.live,
        link: LinkState.live,
        events: [event],
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(bloc.state.unseenEvents, isFalse);
      bloc.add(const LiveEvent.keepWatching());
      await Future<void>.delayed(const Duration(milliseconds: 5));
      session.push(
        phase: ParentPhase.live,
        link: LinkState.live,
        events: [event],
      );
      await Future<void>.delayed(const Duration(milliseconds: 5));
      expect(bloc.state.unseenEvents, isFalse);
      await bloc.close();
    },
  );

  blocTest<LiveBloc, LiveState>(
    'a silent baby phone shows no sound, not a fault',
    build: () => LiveBloc(session: session, clock: clock),
    act: (bloc) {
      session.push(
        phase: ParentPhase.live,
        link: LinkState.live,
        faults: const [FaultKind.mic],
      );
      bloc.add(const LiveEvent.started());
    },
    expect: () => [
      isA<LiveState>()
          .having((s) => s.status, 'status', LiveStatus.noSound)
          .having((s) => liveFault(s.status), 'fault', isFalse),
    ],
  );
}
