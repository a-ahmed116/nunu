import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/time/clock.dart';
import '../../domain/baby_session_repository.dart';
import 'baby_event.dart';
import 'baby_state.dart';

const Duration babyDimAfter = Duration(seconds: 30);
const Duration babyShiftEvery = Duration(minutes: 2);
const Duration babyStartRetry = Duration(seconds: 3);
const _shifts = [(0, 0), (4, 0), (0, 4), (-4, 0), (0, -4)];

class BabyBloc extends Bloc<BabyEvent, BabyState> {
  BabyBloc({required this.session, required this.clock})
    : super(
        const BabyState(
          phase: BabyPhase.waiting,
          watcherCount: 0,
          timer: Duration.zero,
          glow: false,
        ),
      ) {
    on<BabyStarted>(_onStarted);
    on<BabyQrShown>(_onQrShown);
    on<BabyQrHidden>(_onQrHidden);
    on<BabyTapped>(_onTapped);
    on<BabyEndPressed>(_onEnd);
    on<BabySessionChanged>(_onSnapshot);
    on<BabyDimDue>(_onDim);
    on<BabyShiftDue>(_onShift);
    on<BabyTick>(_onTick);
    on<BabyMicSkipped>(_onMicSkipped);
    on<BabyMicRetried>(_onMicRetried);
  }

  final BabySessionRepository session;
  final Clock clock;
  StreamSubscription<BabySessionSnapshot>? _snapshots;
  Timer? _dim;
  Timer? _shift;
  Timer? _tick;
  Timer? _retry;
  Duration? _liveSince;
  var _qr = false;
  var _dimmed = false;
  var _shiftStep = 0;
  var _closed = false;
  var _micSkipped = false;

  Future<void> _onStarted(BabyStarted event, Emitter<BabyState> emit) async {
    await _snapshots?.cancel();
    _snapshots = session.snapshots.listen(
      (_) => add(const BabyEvent.sessionChanged()),
    );
    await _start(emit);
  }

  void _onQrShown(BabyQrShown event, Emitter<BabyState> emit) {
    _qr = true;
    _apply(session.snapshot, emit);
  }

  void _onQrHidden(BabyQrHidden event, Emitter<BabyState> emit) {
    _qr = false;
    _apply(session.snapshot, emit);
  }

  void _onTapped(BabyTapped event, Emitter<BabyState> emit) {
    if (state.phase == BabyPhase.dim) {
      _dimmed = false;
      _armDim();
    } else if (state.phase == BabyPhase.live) {
      _armDim();
    }
    _apply(session.snapshot, emit);
  }

  Future<void> _onEnd(BabyEndPressed event, Emitter<BabyState> emit) async {
    _stopTimers();
    _liveSince = null;
    _dimmed = false;
    _qr = false;
    await session.end();
    await _start(emit);
  }

  void _onSnapshot(BabySessionChanged event, Emitter<BabyState> emit) {
    _apply(session.snapshot, emit);
  }

  void _onDim(BabyDimDue event, Emitter<BabyState> emit) {
    if (!_watching(session.snapshot)) return;
    _dimmed = true;
    _armShift();
    _apply(session.snapshot, emit);
  }

  void _onShift(BabyShiftDue event, Emitter<BabyState> emit) {
    if (state.phase != BabyPhase.dim) return;
    _shiftStep = (_shiftStep + 1) % 5;
    _apply(session.snapshot, emit);
  }

  void _onTick(BabyTick event, Emitter<BabyState> emit) {
    _apply(session.snapshot, emit);
  }

  void _onMicSkipped(BabyMicSkipped event, Emitter<BabyState> emit) {
    _micSkipped = true;
    _apply(session.snapshot, emit);
  }

  Future<void> _onMicRetried(
    BabyMicRetried event,
    Emitter<BabyState> emit,
  ) async {
    await session.retryMic();
    _apply(session.snapshot, emit);
  }

  Future<void> _start(Emitter<BabyState> emit) async {
    _retry?.cancel();
    _retry = null;
    try {
      await session.start();
    } catch (_) {
      if (!_closed) {
        _retry = clock.once(babyStartRetry, () {
          add(const BabyEvent.started());
        });
      }
    }
    _apply(session.snapshot, emit);
  }

  void _apply(BabySessionSnapshot snap, Emitter<BabyState> emit) {
    final wasDim = state.phase == BabyPhase.dim;
    final watching = _watching(snap);
    if (watching && _liveSince == null) {
      _liveSince = clock.uptime();
      _dimmed = false;
      _armDim();
      _tick ??= clock.periodic(const Duration(seconds: 1), () {
        add(const BabyEvent.tick());
      });
    }
    if (!watching) {
      _liveSince = null;
      _dimmed = false;
      _stopLiveTimers();
    }
    final phase = _phase(snap, watching);
    final nowDim = phase == BabyPhase.dim;
    if (nowDim != wasDim) session.setDimmed(nowDim);
    emit(
      BabyState(
        phase: phase,
        watcherCount: snap.watching,
        timer: _liveSince == null
            ? Duration.zero
            : clock.uptime() - _liveSince!,
        glow: snap.glow,
        qr: snap.qr,
        dimX: phase == BabyPhase.dim ? _shifts[_shiftStep].$1 : 0,
        dimY: phase == BabyPhase.dim ? _shifts[_shiftStep].$2 : 0,
        lamp: snap.lamp,
        cameraOk: snap.cameraOk,
        cameraOpen: snap.cameraOpen,
        previewReady: snap.previewReady,
        mic: snap.mic,
      ),
    );
  }

  BabyPhase _phase(BabySessionSnapshot snap, bool watching) {
    if (snap.startFault == BabyStartFault.media) return BabyPhase.blocked;
    if (watching) return _dimmed ? BabyPhase.dim : BabyPhase.live;
    if (_noMic(snap)) return BabyPhase.noMic;
    if (_qr && snap.running && snap.qr.isNotEmpty) return BabyPhase.qr;
    return BabyPhase.waiting;
  }

  bool _noMic(BabySessionSnapshot snap) =>
      !_micSkipped &&
      snap.running &&
      snap.cameraOpen &&
      (snap.mic == BabyMic.refused || snap.mic == BabyMic.silent);

  bool _watching(BabySessionSnapshot snap) =>
      snap.watching > 0 || snap.held > 0;

  void _armDim() {
    _dim?.cancel();
    _dim = clock.once(babyDimAfter, () => add(const BabyEvent.dimDue()));
  }

  void _armShift() {
    _shift?.cancel();
    _shift = clock.periodic(
      babyShiftEvery,
      () => add(const BabyEvent.shiftDue()),
    );
  }

  void _stopLiveTimers() {
    _dim?.cancel();
    _shift?.cancel();
    _tick?.cancel();
    _dim = null;
    _shift = null;
    _tick = null;
  }

  void _stopTimers() {
    _stopLiveTimers();
    _retry?.cancel();
    _retry = null;
  }

  @override
  Future<void> close() async {
    _closed = true;
    _stopTimers();
    await _snapshots?.cancel();
    await session.end();
    return super.close();
  }
}
