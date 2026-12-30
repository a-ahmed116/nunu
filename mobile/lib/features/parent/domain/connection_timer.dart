import '../../../core/time/clock.dart';
import '../../session/domain/link_state.dart';

class ConnectionTimer {
  ConnectionTimer(this.clock);

  final Clock clock;
  var _everLive = false;
  var _running = false;
  DateTime? _runningSince;
  Duration _accumulated = Duration.zero;

  Duration get elapsed {
    if (!_everLive) return Duration.zero;
    if (!_running || _runningSince == null) return _accumulated;
    return _accumulated + clock.now().difference(_runningSince!);
  }

  void onLink(LinkState state) {
    switch (state) {
      case LinkState.connecting:
        break;
      case LinkState.live:
        if (!_everLive) _everLive = true;
        if (!_running) {
          _running = true;
          _runningSince = clock.now();
        }
      case LinkState.reconnecting:
        if (_everLive && !_running) {
          _running = true;
          _runningSince = clock.now();
        }
      case LinkState.lost:
        _freeze();
    }
  }

  void endSession() {
    _everLive = false;
    _running = false;
    _runningSince = null;
    _accumulated = Duration.zero;
  }

  void _freeze() {
    if (!_running || _runningSince == null) return;
    _accumulated += clock.now().difference(_runningSince!);
    _running = false;
    _runningSince = null;
  }
}