import '../../session/domain/event_kind.dart';
import '../presentation/bloc/live_state.dart';

const int ribbonMinutes = 84;

enum RibbonKind { quiet, movement, cry }

class RibbonBar {
  const RibbonBar(this.kind, this.peak);

  final RibbonKind kind;
  final double peak;
}

List<RibbonBar?> ribbonBars(LiveLog log, DateTime now) {
  final current = _minuteIndex(now);
  final peaks = List<double?>.filled(ribbonMinutes, null);
  for (final minute in log.minutes) {
    final age = current - _minuteIndex(minute.minute);
    if (age >= 0 && age < ribbonMinutes) {
      peaks[age] = minute.peak.clamp(0.0, 1.0);
    }
  }
  final kinds = List<RibbonKind?>.filled(ribbonMinutes, null);
  for (final event in log.events) {
    final isCry = event.kind == EventKind.cry;
    final lengthMs = event.lengthMs;
    final DateTime end;
    if (lengthMs != null && lengthMs > 0) {
      end = event.at.add(Duration(milliseconds: lengthMs - 1));
    } else {
      end = lengthMs == null && isCry ? now : event.at;
    }
    final newest = current - _minuteIndex(end);
    final oldest = current - _minuteIndex(event.at);
    for (
      var age = newest < 0 ? 0 : newest;
      age <= oldest && age < ribbonMinutes;
      age++
    ) {
      if (isCry) {
        kinds[age] = RibbonKind.cry;
      } else {
        kinds[age] ??= RibbonKind.movement;
      }
    }
  }
  return List.generate(ribbonMinutes, (age) {
    final kind = kinds[age];
    final peak = peaks[age];
    if (kind == null && peak == null) return null;
    return RibbonBar(kind ?? RibbonKind.quiet, peak ?? 0);
  });
}

int _minuteIndex(DateTime time) =>
    time.millisecondsSinceEpoch ~/ Duration.millisecondsPerMinute;
