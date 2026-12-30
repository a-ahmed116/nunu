import '../../session/domain/fault_kind.dart';
import '../../session/domain/link_state.dart';
import '../../session/domain/nearby_phone.dart';
import '../../session/domain/night_event.dart';
import '../../session/domain/torch_state.dart';
import '../domain/night_log.dart';

class ParentSessionSnapshot {
  const ParentSessionSnapshot({
    required this.link,
    required this.connecting,
    required this.unreachable,
    required this.endedClean,
    required this.faults,
    required this.sirenNeeded,
    required this.crying,
    required this.battery,
    required this.charging,
    required this.torch,
    required this.nightOn,
    required this.nightAuto,
    required this.level,
    required this.timer,
    required this.events,
    required this.minutes,
    required this.sessionId,
  });

  final LinkState link;
  final bool connecting;
  final bool unreachable;
  final bool endedClean;
  final List<FaultKind> faults;
  final bool sirenNeeded;
  final bool crying;
  final double? battery;
  final bool charging;
  final TorchState torch;
  final bool nightOn;
  final bool nightAuto;
  final double level;
  final Duration timer;
  final List<NightEvent> events;
  final List<NightLogMinute> minutes;
  final String? sessionId;

  static const idle = ParentSessionSnapshot(
    link: LinkState.connecting,
    connecting: false,
    unreachable: false,
    endedClean: false,
    faults: [],
    sirenNeeded: false,
    crying: false,
    battery: null,
    charging: false,
    torch: TorchState.none,
    nightOn: false,
    nightAuto: true,
    level: 0,
    timer: Duration.zero,
    events: [],
    minutes: [],
    sessionId: null,
  );
}

abstract interface class ParentSessionRepository {
  Stream<ParentSessionSnapshot> get snapshots;
  ParentSessionSnapshot get snapshot;
  Stream<List<NearbyPhone>> get phones;

  Future<void> startFind();
  Future<void> connect(NearbyPhone phone);
  Future<void> setTorch(bool on);
  Future<void> setNight(bool on);
  Future<void> stopAlarm();
  void setAppInFront(bool inFront);
  Future<void> end();
}
