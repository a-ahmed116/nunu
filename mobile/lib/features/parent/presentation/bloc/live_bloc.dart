import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/time/clock.dart';
import '../../../session/domain/fault_kind.dart';
import '../../../session/domain/link_state.dart';
import '../../../session/domain/torch_state.dart';
import '../../domain/live_log.dart';
import '../../domain/parent_session_repository.dart';
import 'live_event.dart';
import 'live_state.dart';

class LiveBloc extends Bloc<LiveEvent, LiveState> {
  LiveBloc({required this.session, required this.clock}) : super(_blank()) {
    on<LiveStarted>(_onStarted);
    on<LivePictureTapped>(_onPicture);
    on<LiveSoundToggled>(_onSound);
    on<LiveFlashToggled>(_onFlash);
    on<LiveFlashLevel>(_onFlashLevel);
    on<LiveNightToggled>(_onNight);
    on<LiveSheetOpened>(_onSheet);
    on<LiveEndPressed>(_onEndPressed);
    on<LiveEndConfirmed>(_onEndConfirmed);
    on<LiveKeepWatching>(_onKeep);
    on<LiveAlarmStopped>(_onAlarm);
    on<LiveSessionChanged>(_onSnapshot);
    on<LiveFirstFrame>(_onFirstFrame);
  }

  final ParentSessionRepository session;
  final Clock clock;
  StreamSubscription<ParentSessionSnapshot>? _snapshots;
  int? _seenEventId;
  Object? _stream;
  var _flashLevel = 0.1;

  static LiveState _blank() => const LiveState(
    status: LiveStatus.quiet,
    timer: Duration.zero,
    battery: null,
    batteryLow: false,
    soundOn: true,
    torch: TorchState.none,
    torchLevel: null,
    nightOn: false,
    controlsVisible: true,
    unseenEvents: false,
    log: LiveLog(minutes: [], events: []),
    overlay: LiveOverlay.none,
    alarmOn: false,
    lastPictureTime: null,
    inWindow: false,
    ended: null,
    pictureShown: false,
  );

  Future<void> _onStarted(LiveStarted event, Emitter<LiveState> emit) async {
    await _snapshots?.cancel();
    _snapshots = session.snapshots.listen(
      (_) => add(const LiveEvent.sessionChanged()),
    );
    _apply(session.snapshot, emit);
  }

  void _onPicture(LivePictureTapped event, Emitter<LiveState> emit) {
    if (state.alarmOn) return;
    emit(state.copyWith(controlsVisible: !state.controlsVisible));
  }

  Future<void> _onSound(LiveSoundToggled event, Emitter<LiveState> emit) async {
    await session.setSound(!session.snapshot.soundOn);
  }

  Future<void> _onFlash(LiveFlashToggled event, Emitter<LiveState> emit) async {
    if (session.snapshot.torch == TorchState.none) return;
    await session.setTorch(
      session.snapshot.torch != TorchState.on,
      _flashLevel,
    );
  }

  Future<void> _onFlashLevel(
    LiveFlashLevel event,
    Emitter<LiveState> emit,
  ) async {
    _flashLevel = event.level;
    if (session.snapshot.torch != TorchState.on) return;
    await session.setTorch(true, _flashLevel);
  }

  Future<void> _onNight(LiveNightToggled event, Emitter<LiveState> emit) async {
    await session.setNight(!session.snapshot.nightOn);
  }

  void _onSheet(LiveSheetOpened event, Emitter<LiveState> emit) {
    _seenEventId = _lastEventId(session.snapshot);
    emit(state.copyWith(overlay: LiveOverlay.sheet, unseenEvents: false));
  }

  Future<void> _onEndPressed(
    LiveEndPressed event,
    Emitter<LiveState> emit,
  ) async {
    emit(state.copyWith(overlay: LiveOverlay.confirm));
    if (state.alarmOn) await session.stopAlarm();
  }

  Future<void> _onEndConfirmed(
    LiveEndConfirmed event,
    Emitter<LiveState> emit,
  ) async {
    emit(state.copyWith(overlay: LiveOverlay.none));
    await session.end();
  }

  void _onKeep(LiveKeepWatching event, Emitter<LiveState> emit) {
    emit(state.copyWith(overlay: LiveOverlay.none));
  }

  Future<void> _onAlarm(LiveAlarmStopped event, Emitter<LiveState> emit) async {
    await session.stopAlarm();
  }

  void _onSnapshot(LiveSessionChanged event, Emitter<LiveState> emit) {
    _apply(session.snapshot, emit);
  }

  void _onFirstFrame(LiveFirstFrame event, Emitter<LiveState> emit) {
    if (state.pictureShown) return;
    emit(state.copyWith(pictureShown: true));
  }

  void _apply(ParentSessionSnapshot snap, Emitter<LiveState> emit) {
    final status = _status(snap);
    final faultNow =
        snap.sirenNeeded ||
        status == LiveStatus.lost ||
        status == LiveStatus.cameraStopped ||
        status == LiveStatus.microphoneStopped;
    final faultWas =
        state.alarmOn ||
        state.status == LiveStatus.lost ||
        state.status == LiveStatus.cameraStopped ||
        state.status == LiveStatus.microphoneStopped;
    final lastId = _lastEventId(snap);
    var unseen = state.unseenEvents;
    if (state.overlay == LiveOverlay.sheet) {
      _seenEventId = lastId;
      unseen = false;
    } else if (lastId != null && lastId != _seenEventId) {
      unseen = true;
    }
    final stream = snap.remoteStream;
    final pictureShown = identical(stream, _stream) && state.pictureShown;
    _stream = stream;
    final pausedNow = status == LiveStatus.videoPaused;
    final pausedWas = state.status == LiveStatus.videoPaused;
    emit(
      LiveState(
        status: status,
        timer: snap.timer,
        battery: snap.battery == null ? null : snap.battery! * 100,
        batteryLow:
            snap.battery != null && snap.battery! <= 0.2 && !snap.charging,
        soundOn: snap.soundOn,
        torch: snap.torch,
        torchLevel: snap.torchLevel,
        nightOn: snap.nightOn,
        controlsVisible: (faultNow && !faultWas) || (pausedNow && !pausedWas)
            ? true
            : state.controlsVisible,
        unseenEvents: unseen,
        log: LiveLog(
          minutes: [
            for (final minute in snap.minutes)
              NightMinute(minute: minute.minute, peak: minute.peak),
          ],
          events: snap.events,
        ),
        overlay: snap.sirenNeeded && !state.alarmOn
            ? LiveOverlay.none
            : state.overlay,
        alarmOn: snap.sirenNeeded,
        lastPictureTime:
            snap.link == LinkState.live &&
                !snap.faults.contains(FaultKind.camera) &&
                !snap.videoPaused
            ? clock.now()
            : state.lastPictureTime,
        inWindow: false,
        ended: snap.phase == ParentPhase.ended ? snap.endReason : null,
        pictureShown: pictureShown,
      ),
    );
  }

  int? _lastEventId(ParentSessionSnapshot snap) =>
      snap.events.isEmpty ? null : snap.events.last.id;

  LiveStatus _status(ParentSessionSnapshot snap) {
    if (snap.faults.contains(FaultKind.lost) || snap.link == LinkState.lost) {
      return LiveStatus.lost;
    }
    if (snap.faults.contains(FaultKind.camera)) {
      return LiveStatus.cameraStopped;
    }
    if (snap.faults.contains(FaultKind.mic)) {
      return LiveStatus.microphoneStopped;
    }
    if (snap.link == LinkState.reconnecting) return LiveStatus.reconnecting;
    if (snap.crying) return LiveStatus.crying;
    if (snap.videoPaused) return LiveStatus.videoPaused;
    return LiveStatus.quiet;
  }

  @override
  Future<void> close() async {
    await _snapshots?.cancel();
    await session.end();
    return super.close();
  }
}
