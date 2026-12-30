import '../../../core/time/clock.dart';

const int commandLimitPerSecond = 20;

class CommandLimiter {
  CommandLimiter(this.clock);

  final Clock clock;
  final List<DateTime> _stamps = [];

  bool allow() {
    final now = clock.now();
    _stamps.removeWhere(
      (stamp) => now.difference(stamp) >= const Duration(seconds: 1),
    );
    if (_stamps.length >= commandLimitPerSecond) return false;
    _stamps.add(now);
    return true;
  }
}
