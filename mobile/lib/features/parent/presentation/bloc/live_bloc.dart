import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/time/clock.dart';
import '../../../session/domain/fault_kind.dart';
import '../../../session/domain/link_state.dart';
import '../../../session/domain/torch_state.dart';
import '../../domain/parent_session_repository.dart';
import 'live_event.dart';
import 'live_state.dart';

class LiveBloc extends Bloc<LiveEvent, LiveState> {
  LiveBloc({
    required this.session,
    required this.clock,
  }) : super(_blank()) {
    on<LiveStarted>(_onStarted);
    on<LivePictureTapped>(_onPicture);
    on<LiveSoundToggled>(_onSound);
    on<LiveFlashToggled>(_onFlash);
    on<LiveNightToggled>(_onNight);
    on<LiveSheetOpened>(_onSheet);
    on<LiveEndPressed>(_onEndPressed);
    on<LiveEndConfirmed>(_onEndConfirmed);
    on<LiveKeepWatching>(_onKeep);
    on<LiveAlarmStopped>(_onAlarm);
    on<LiveSessionChanged>(_onSnapshot);
  }

  final ParentSessionRepository session;
  final Clock clock;
  StreamSubscription<ParentSessionSnapshot>? _snapshots;
  var _controlsVisible = true;
  var _overlay = LiveOverlay.none;
  var _unseen = false;
  int? _seenEventId;
  DateTime? _lastPicture;
  var _faultActive = false;

  static LiveState _blank() => const LiveState(
        status: LiveStatus.quiet,
        timer: Duration.zero,
        battery: null,
        batteryLow: false,
        soundOn: true,
        torch: TorchState.none,
        nightOn: false,
        controlsVisible: true,
        unseenEvents: false,
        log: LiveLog(minutes: [], events: []),
        overlay: LiveOverlay.none,
        alarmOn: false,
        lastPictureTime: null,
        inWindow: false,
        ended: null,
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
    _controlsVisible = !_controlsVisible;
    emit(state.copyWith(controlsVisible: _controlsVisible));
  }

  Future<void> _onSound(LiveSoundToggled event, Emitter<LiveState> emit) async {
    await session.setSound(!session.snapshot.soundOn);
  }

  Future<void> _onFlash(LiveFlashToggled event, Emitter<LiveState> emit) async {
    if (session.snapshot.torch == TorchState.none) return;
    await session.setTorch(session.snapshot.torch != TorchState.on);
  }

  Future<void> _onNight(LiveNightToggled event, Emitter<LiveState> emit) async {
    await session.setNight(!session.snapshot.nightOn);
  }

  void _onSheet(LiveSheetOpened event, Emitter<LiveState> emit) {
    _overlay = LiveOverlay.sheet;
    _unseen = false;
    _seenEventId = _lastEventId(session.snapshot);
    emit(state.copyWith(overlay: _overlay, unseenEvents: false));
  }

  void _onEndPressed(LiveEndPressed event, Emitter<LiveState> emit) {
    _overlay = LiveOverlay.confirm;
    emit(state.copyWith(overlay: _overlay));
  }

  Future<void> _onEndConfirmed(
    LiveEndConfirmed event,
    Emitter<LiveState> emit,
  ) async {
    _overlay = LiveOverlay.none;
    await session.end();
  }

  void _onKeep(LiveKeepWatching event, Emitter<LiveState> emit) {
    _overlay = LiveOverlay.none;
    emit(state.copyWith(overlay: _overlay));
  }

  Future<void> _onAlarm(
    LiveAlarmStopped event,
    Emitter<LiveState> emit,
  ) async {
    await session.stopAlarm();
  }

  void _onSnapshot(LiveSessionChanged event, Emitter<LiveState> emit) {
    _apply(session.snapshot, emit);
  }

  void _apply(ParentSessionSnapshot snap, Emitter<LiveState> emit) {
    if (snap.link == LinkState.live &&
        !snap.faults.contains(FaultKind.camera)) {
      _lastPicture = clock.now();
    }
    final lastId = _lastEventId(snap);
    if (lastId != null &&
        lastId != _seenEventId &&
        _overlay != LiveOverlay.sheet) {
      _unseen = true;
    }
    final status = _status(snap);
    final faultNow = snap.sirenNeeded ||
        status == LiveStatus.lost ||
        status == LiveStatus.cameraStopped ||
        status == LiveStatus.microphoneStopped;
    if (faultNow && !_faultActive) {
      _controlsVisible = true;
    }
    _faultActive = faultNow;
    emit(
      LiveState(
        status: status,
        timer: snap.timer,
        battery: snap.battery == null ? null : snap.battery! * 100,
        batteryLow: snap.battery != null &&
            snap.battery! <= 0.2 &&
            !snap.charging,
        soundOn: snap.soundOn,
        torch: snap.torch,
        nightOn: snap.nightOn,
        controlsVisible: _controlsVisible,
        unseenEvents: _unseen,
        log: LiveLog(
          minutes: [
            for (final minute in snap.minutes)
              NightMinute(minute: minute.minute, peak: minute.peak),
          ],
          events: snap.events,
        ),
        overlay: _overlay,
        alarmOn: snap.sirenNeeded,
        lastPictureTime: _lastPicture,
        inWindow: false,
        ended: snap.phase == ParentPhase.ended ? snap.endReason : null,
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
    return LiveStatus.quiet;
  }

  @override
  Future<void> close() async {
    await _snapshots?.cancel();
    await session.end();
    return super.close();
  }
}
