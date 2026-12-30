import '../../../core/time/clock.dart';

const Duration wakeQuietRequired = Duration(minutes: 10);
const Duration wakeMovementWindow = Duration(seconds: 20);
const int wakeMovementSecondsRequired = 12;
const double wakeMovementShareThreshold = 0.04;

class WakeJudge {
  WakeJudge(this.clock) : _startedAt = clock.now();

  final Clock clock;
  final DateTime _startedAt;
  DateTime? _lastMotionAt;
  final Map<DateTime, bool> _secondMotion = {};

  bool get waking => _evaluate();

  void addShare(double share) {
    final now = clock.now();
    final second = _floorSecond(now);
    final active = share >= wakeMovementShareThreshold;
    final prev = _secondMotion[second];
    _secondMotion[second] = prev == true || active;
    if (active) _lastMotionAt = now;
    _trim(now);
  }

  bool _evaluate() {
    final now = clock.now();
    final windowStart = now.subtract(wakeMovementWindow);
    if (!_quietBefore(windowStart)) return false;
    var activeSeconds = 0;
    for (final entry in _secondMotion.entries) {
      if (entry.key.isBefore(windowStart)) continue;
      if (entry.value) activeSeconds += 1;
    }
    return activeSeconds >= wakeMovementSecondsRequired;
  }

  bool _quietBefore(DateTime windowStart) {
    final quietFrom = windowStart.subtract(wakeQuietRequired);
    if (_startedAt.isAfter(quietFrom)) return false;
    final last = _lastMotionAt;
    if (last != null && !last.isBefore(windowStart) && last.isAfter(quietFrom)) {
      final motionInQuiet = _secondMotion.entries.any(
        (entry) =>
            !entry.key.isBefore(quietFrom) &&
            entry.key.isBefore(windowStart) &&
            entry.value,
      );
      if (motionInQuiet) return false;
    }
    for (final entry in _secondMotion.entries) {
      if (entry.key.isBefore(quietFrom)) continue;
      if (!entry.key.isBefore(windowStart)) continue;
      if (entry.value) return false;
    }
    return true;
  }

  void _trim(DateTime now) {
    final keepFrom = now.subtract(wakeMovementWindow + wakeQuietRequired);
    _secondMotion.removeWhere((key, _) => key.isBefore(keepFrom));
  }

  DateTime _floorSecond(DateTime at) => at.isUtc
      ? DateTime.utc(at.year, at.month, at.day, at.hour, at.minute, at.second)
      : DateTime(at.year, at.month, at.day, at.hour, at.minute, at.second);
}
