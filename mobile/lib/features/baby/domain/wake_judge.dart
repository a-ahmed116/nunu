import '../../../core/time/clock.dart';
import 'scene_quiet.dart';

const Duration wakeQuietRequired = Duration(minutes: 10);
const Duration wakeMovementWindow = Duration(seconds: 20);
const int wakeMovementSecondsRequired = 12;
const double wakeMovementShareThreshold = 0.04;

class WakeJudge {
  WakeJudge(this.clock, {SceneQuiet? scene})
      : scene = scene ?? SceneQuiet(clock),
        _startedAt = clock.uptime();

  final Clock clock;
  final SceneQuiet scene;
  final Duration _startedAt;
  Duration? _lastMotionAt;
  final Map<int, bool> _secondMotion = {};

  bool get waking => _evaluate();

  void onSceneChange() {
    scene.markChange();
  }

  void addShare(double share) {
    if (scene.ignoring) return;
    final now = clock.uptime();
    final second = now.inSeconds;
    final active = share >= wakeMovementShareThreshold;
    final prev = _secondMotion[second];
    _secondMotion[second] = prev == true || active;
    if (active) _lastMotionAt = now;
    _trim(now);
  }

  bool _evaluate() {
    final now = clock.uptime();
    final windowStart = now - wakeMovementWindow;
    if (!_quietBefore(windowStart)) return false;
    var activeSeconds = 0;
    final startSecond = windowStart.inSeconds;
    for (final entry in _secondMotion.entries) {
      if (entry.key < startSecond) continue;
      if (entry.value) activeSeconds += 1;
    }
    return activeSeconds >= wakeMovementSecondsRequired;
  }

  bool _quietBefore(Duration windowStart) {
    final quietFrom = windowStart - wakeQuietRequired;
    if (_startedAt > quietFrom) return false;
    final last = _lastMotionAt;
    if (last != null && last >= windowStart && last > quietFrom) {
      final motionInQuiet = _secondMotion.entries.any(
        (entry) =>
            entry.key >= quietFrom.inSeconds &&
            entry.key < windowStart.inSeconds &&
            entry.value,
      );
      if (motionInQuiet) return false;
    }
    for (final entry in _secondMotion.entries) {
      if (entry.key < quietFrom.inSeconds) continue;
      if (entry.key >= windowStart.inSeconds) continue;
      if (entry.value) return false;
    }
    return true;
  }

  void _trim(Duration now) {
    final keepFrom = (now - wakeMovementWindow - wakeQuietRequired).inSeconds;
    _secondMotion.removeWhere((key, _) => key < keepFrom);
  }
}
