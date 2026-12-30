import '../../../core/time/clock.dart';

const int commandLimitPerSecond = 20;

class CommandLimiter {
  CommandLimiter(this.clock);

  final Clock clock;
  final List<Duration> _stamps = [];

  bool allow() {
    final now = clock.uptime();
    _stamps.removeWhere(
      (stamp) => now - stamp >= const Duration(seconds: 1),
    );
    if (_stamps.length >= commandLimitPerSecond) return false;
    _stamps.add(now);
    return true;
  }
}
