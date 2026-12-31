import 'package:flutter/foundation.dart';

import '../../session/domain/fault_kind.dart';
import '../../session/domain/link_state.dart';
import '../../session/domain/nearby_phone.dart';
import '../../session/domain/night_event.dart';
import '../../session/domain/torch_state.dart';
import 'night_log.dart';

enum ParentPhase { idle, connecting, live, unreachable, ended }

enum ParentEndReason { user, babyEnd, lost, full, version }

class ParentSessionSnapshot {
  const ParentSessionSnapshot({
    required this.phase,
    required this.link,
    required this.endReason,
    required this.faults,
    required this.sirenNeeded,
    required this.crying,
    required this.battery,
    required this.charging,
    required this.torch,
    required this.nightOn,
    required this.nightAuto,
    required this.soundOn,
    required this.timer,
    required this.events,
    required this.minutes,
    required this.sessionId,
    required this.remoteStream,
    this.videoPaused = false,
    this.torchLevel,
  });

  final ParentPhase phase;
  final LinkState link;
  final ParentEndReason? endReason;
  final List<FaultKind> faults;
  final bool sirenNeeded;
  final bool crying;
  final double? battery;
  final bool charging;
  final TorchState torch;
  final bool nightOn;
  final bool nightAuto;
  final bool soundOn;
  final Duration timer;
  final List<NightEvent> events;
  final List<NightLogMinute> minutes;
  final String? sessionId;
  final Object? remoteStream;
  final bool videoPaused;
  final double? torchLevel;

  static const idle = ParentSessionSnapshot(
    phase: ParentPhase.idle,
    link: LinkState.connecting,
    endReason: null,
    faults: [],
    sirenNeeded: false,
    crying: false,
    battery: null,
    charging: false,
    torch: TorchState.none,
    nightOn: false,
    nightAuto: true,
    soundOn: true,
    timer: Duration.zero,
    events: [],
    minutes: [],
    sessionId: null,
    remoteStream: null,
    videoPaused: false,
    torchLevel: null,
  );

  bool get connecting => phase == ParentPhase.connecting;
  bool get unreachable => phase == ParentPhase.unreachable;
  bool get endedClean =>
      phase == ParentPhase.ended &&
      (endReason == ParentEndReason.user ||
          endReason == ParentEndReason.babyEnd);
}

abstract interface class ParentSessionRepository {
  Stream<ParentSessionSnapshot> get snapshots;
  ParentSessionSnapshot get snapshot;
  ValueListenable<double> get level;
  Stream<List<NearbyPhone>> get phones;

  Future<void> startFind();
  Future<void> stopFind();
  Future<void> connect(NearbyPhone phone);
  Future<void> setTorch(bool on, [double level = 1]);
  Future<void> setNight(bool on);
  Future<void> setSound(bool on);
  Future<void> applySettings();
  Future<void> stopAlarm();
  Future<void> attachWindow({
    required String remoteTrackId,
    required bool autoEnter,
    required int width,
    required int height,
  });
  Future<void> setWindowRimLost(bool lost);
  void setAppInFront(bool inFront);
  Future<void> end();
}
