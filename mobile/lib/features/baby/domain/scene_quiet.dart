import '../../../core/time/clock.dart';

const Duration sceneQuietHold = Duration(seconds: 3);

class SceneQuiet {
  SceneQuiet(this.clock);

  final Clock clock;
  Duration? _until;

  void markChange() {
    _until = clock.uptime() + sceneQuietHold;
  }

  bool get ignoring {
    final until = _until;
    if (until == null) return false;
    return clock.uptime() < until;
  }
}
