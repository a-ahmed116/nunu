import '../../../core/time/clock.dart';
import '../../session/domain/event_kind.dart';

const Duration alertLimitWindow = Duration(seconds: 60);

class AlertLimiter {
  AlertLimiter(this.clock);

  final Clock clock;
  final Map<EventKind, Duration> _lastAt = {};

  bool allow(EventKind kind) {
    final now = clock.uptime();
    final last = _lastAt[kind];
    if (last != null && now - last < alertLimitWindow) {
      return false;
    }
    _lastAt[kind] = now;
    return true;
  }

  void reset() => _lastAt.clear();
}