import '../../../core/time/clock.dart';
import '../../session/domain/sensitivity_level.dart';

const Map<SensitivityLevel, double> motionShareThresholds = {
  SensitivityLevel.low: 0.08,
  SensitivityLevel.medium: 0.04,
  SensitivityLevel.high: 0.02,
};

const Duration motionIgnoreAfterChange = Duration(seconds: 3);

class MotionJudge {
  MotionJudge({required this.clock, required this.sensitivity});

  final Clock clock;
  SensitivityLevel sensitivity;
  DateTime? _ignoredUntil;
  double? _prevShare;
  var _moving = false;

  bool get moving => _moving;

  double get threshold => motionShareThresholds[sensitivity]!;

  void onSceneChange() {
    _ignoredUntil = clock.now().add(motionIgnoreAfterChange);
    _prevShare = null;
    _moving = false;
  }

  void addShare(double share) {
    final now = clock.now();
    if (_ignoredUntil != null && now.isBefore(_ignoredUntil!)) {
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