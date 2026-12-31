import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/night_event.dart';
import 'package:nunu/features/session/domain/torch_state.dart';

class FakeParentSession implements ParentSessionRepository {
  final _snapshots = StreamController<ParentSessionSnapshot>.broadcast();
  final phonesNow = StreamController<List<NearbyPhone>>.broadcast();
  ParentSessionSnapshot _snapshot = ParentSessionSnapshot.idle;
  final _level = ValueNotifier<double>(0);
  var failConnect = false;
  ParentEndReason? failReason;
  var ended = 0;
  var finds = 0;
  var connects = 0;
  var alarmStops = 0;
  final torchCalls = <(bool, double)>[];
  final attachedTracks = <String>[];
  final attachResults = <bool>[];
  var attachThrows = false;

  void setPhase(ParentPhase phase, {ParentEndReason? reason}) {
    push(
      phase: phase,
      link: phase == ParentPhase.live ? LinkState.live : LinkState.connecting,
      reason: reason,
    );
  }

  void push({
    required ParentPhase phase,
    required LinkState link,
    List<FaultKind> faults = const [],
    bool siren = false,
    ParentEndReason? reason,
    List<NightEvent> events = const [],
    bool crying = false,
    bool videoPaused = false,
    TorchState torch = TorchState.off,
    double? torchLevel,
    Object? remoteStream = 'stream',
  }) {
    _snapshot = ParentSessionSnapshot(
      phase: phase,
      link: link,
      endReason: reason,
      faults: faults,
      sirenNeeded: siren,
      crying: crying,
      battery: 0.8,
      charging: false,
      torch: torch,
      torchLevel: torchLevel,
      nightOn: false,
      nightAuto: true,
      soundOn: true,
      timer: const Duration(seconds: 3),
      events: events,
      minutes: const [],
      sessionId: 's',
      remoteStream: remoteStream,
      videoPaused: videoPaused,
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
  Future<void> setTorch(bool on, [double level = 1]) async {
    torchCalls.add((on, level));
  }

  @override
  Future<void> setNight(bool on) async {}

  @override
  Future<void> setSound(bool on) async {}

  @override
  Future<void> applySettings() async {}

  @override
  Future<void> stopAlarm() async {
    alarmStops += 1;
    push(
      phase: _snapshot.phase,
      link: _snapshot.link,
      faults: _snapshot.faults,
      siren: false,
      reason: _snapshot.endReason,
      events: _snapshot.events,
      crying: _snapshot.crying,
      videoPaused: _snapshot.videoPaused,
      remoteStream: _snapshot.remoteStream,
    );
  }

  @override
  Future<bool> attachWindow({
    required String remoteTrackId,
    required bool autoEnter,
  }) async {
    attachedTracks.add(remoteTrackId);
    if (attachThrows) {
      attachThrows = false;
      throw StateError('attach failed');
    }
    if (attachResults.isEmpty) return true;
    return attachResults.removeAt(0);
  }

  @override
  Future<void> setWindowRimLost(bool lost) async {}

  @override
  void setAppInFront(bool inFront) {}

  @override
  Future<void> end() async {
    ended += 1;
    push(
      phase: ParentPhase.ended,
      link: LinkState.connecting,
      reason: ParentEndReason.user,
    );
  }
}
