import '../../../core/time/clock.dart';
import '../../session/domain/sensitivity_level.dart';
import 'scene_quiet.dart';

const Map<SensitivityLevel, double> motionShareThresholds = {
  SensitivityLevel.low: 0.08,
  SensitivityLevel.medium: 0.04,
  SensitivityLevel.high: 0.02,
};

class MotionJudge {
  MotionJudge({
    required this.clock,
    required this.sensitivity,
    SceneQuiet? scene,
  }) : scene = scene ?? SceneQuiet(clock);

  final Clock clock;
  SensitivityLevel sensitivity;
  final SceneQuiet scene;
  double? _prevShare;
  var _moving = false;

  bool get moving => _moving;

  double get threshold => motionShareThresholds[sensitivity]!;

  void onSceneChange() {
    scene.markChange();
    _prevShare = null;
    _moving = false;
  }

  void addShare(double share) {
    if (scene.ignoring) {
      _prevShare = null;
      _moving = false;
      return;
    }
    if (share >= threshold) {
      if (_prevShare != null && _prevShare! >= threshold) {
        _moving = true;
      }
    } else {
      _moving = false;
    }
    _prevShare = share;
  }
}
