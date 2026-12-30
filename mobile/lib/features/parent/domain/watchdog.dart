import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/time/clock.dart';
import '../../session/domain/fault_kind.dart';
import '../../session/domain/link_state.dart';

const Duration silenceLimit = Duration(seconds: 10);
const Duration linkLimit = Duration(seconds: 10);
const Duration watchdogTick = Duration(milliseconds: 500);

class WatchdogSnapshot {
  const WatchdogSnapshot({required this.faults, required this.sirenNeeded});

  final List<FaultKind> faults;
  final bool sirenNeeded;

  static const idle = WatchdogSnapshot(faults: [], sirenNeeded: false);

  @override
  bool operator ==(Object other) =>
      other is WatchdogSnapshot &&
      sirenNeeded == other.sirenNeeded &&
      listEquals(faults, other.faults);

  @override
  int get hashCode => Object.hash(sirenNeeded, Object.hashAll(faults));
}

List<FaultKind> sortFaults(Iterable<FaultKind> kinds) {
  final present = kinds.toSet();
  return FaultKind.values.where(present.contains).toList(growable: false);
}

List<FaultKind> faultsFromStatus({required bool camera, required bool mic}) {
  return [
    if (!camera) FaultKind.camera,
    if (!mic) FaultKind.mic,
  ];
}

class Watchdog {
  Watchdog(this.clock);

  final Clock clock;
  final _changes = StreamController<WatchdogSnapshot>.broadcast();
  Timer? _timer;
  var _running = false;
  var _watching = false;
  Duration? _lastStatusAt;
  Duration? _notLiveSince;
  final Set<FaultKind> _reported = {};
  Set<FaultKind> _active = {};
  var _sirenNeeded = false;
  WatchdogSnapshot _snapshot = WatchdogSnapshot.idle;
  LinkState _link = LinkState.connecting;

  Stream<WatchdogSnapshot> get changes => _changes.stream;

  void start() {
    if (_running) return;
    _running = true;
    _watching = false;
    _lastStatusAt = null;
    _notLiveSince = null;
    _link = LinkState.connecting;
    _reported.clear();
    _active = {};
    _sirenNeeded = false;
    _snapshot = WatchdogSnapshot.idle;
    _timer ??= clock.periodic(watchdogTick, tick);
  }

  void stop() {
    final wasActive = _snapshot != WatchdogSnapshot.idle;
    _running = false;
    _watching = false;
    _timer?.cancel();
    _timer = null;
    _reported.clear();
    _active = {};
    _sirenNeeded = false;
    _snapshot = WatchdogSnapshot.idle;
    if (wasActive) _emit(WatchdogSnapshot.idle);
  }

  void setLink(LinkState state) {
    if (!_running) return;
    _link = state;
    if (state == LinkState.live) {
      _watching = true;
      _lastStatusAt ??= clock.uptime();
      _notLiveSince = null;
    } else if (_watching) {
      _notLiveSince ??= clock.uptime();
    }
    tick();
  }

  void receiveStatus(Iterable<FaultKind> faults) {
    if (!_running) return;
    _lastStatusAt = clock.uptime();
    _reported
      ..clear()
      ..addAll(faults);
    tick();
  }

  void receiveFault(FaultKind kind) {
    if (!_running) return;
    _reported.add(kind);
    tick();
  }

  void acknowledge() {
    if (!_running || !_sirenNeeded) return;
    _sirenNeeded = false;
    tick();
  }

  void tick() {
    if (!_running) return;
    final now = clock.uptime();
    final next = <FaultKind>{..._reported};
    if (_isLost(now)) next.add(FaultKind.lost);
    for (final kind in next) {
      if (!_active.contains(kind)) _sirenNeeded = true;
    }
    if (next.isEmpty) _sirenNeeded = false;
    _active = next;
    final faults = sortFaults(_active);
    final changed = _snapshot.sirenNeeded != _sirenNeeded ||
        !listEquals(_snapshot.faults, faults);
    if (!changed) return;
    _snapshot = WatchdogSnapshot(faults: faults, sirenNeeded: _sirenNeeded);
    _emit(_snapshot);
  }

  WatchdogSnapshot get snapshot => _snapshot;

  bool _isLost(Duration now) {
    if (!_watching) return false;
    final last = _lastStatusAt;
    final silent = last != null && now - last >= silenceLimit;
    final notLive = _notLiveSince;
    final linkLost = _link == LinkState.lost ||
        (notLive != null && now - notLive >= linkLimit);
    return silent || linkLost;
  }

  void _emit(WatchdogSnapshot value) {
    if (!_changes.isClosed) _changes.add(value);
  }
}
