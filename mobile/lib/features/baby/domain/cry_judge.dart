import '../../../core/time/clock.dart';
import '../../session/domain/sensitivity_level.dart';

enum CryPlatform { android, ios }

const Map<CryPlatform, Map<SensitivityLevel, double>> cryScoreThresholds = {
  CryPlatform.android: {
    SensitivityLevel.low: 0.55,
    SensitivityLevel.medium: 0.40,
    SensitivityLevel.high: 0.25,
  },
  CryPlatform.ios: {
    SensitivityLevel.low: 0.55,
    SensitivityLevel.medium: 0.40,
    SensitivityLevel.high: 0.25,
  },
};

const Duration cryMeanWindow = Duration(seconds: 3);
const Duration cryEndBelow = Duration(seconds: 5);

class CryJudge {
  CryJudge({
    required this.clock,
    required this.platform,
    required this.sensitivity,
  });

  final Clock clock;
  final CryPlatform platform;
  SensitivityLevel sensitivity;
  final List<_TimedScore> _samples = [];
  var _crying = false;
  DateTime? _belowSince;

  bool get crying => _crying;

  double get threshold =>
      cryScoreThresholds[platform]![sensitivity]!;

  void addScore(double score) {
    final now = clock.now();
    _samples.add(_TimedScore(at: now, score: score));
    _trim(now);
    if (_crying) {
      _checkEnd(now);
    } else {
      _checkStart(now);
    }
  }

  void _checkStart(DateTime now) {
    final mean = _meanSince(now.subtract(cryMeanWindow), now);
    if (mean != null && mean >= threshold) {
      _crying = true;
      _belowSince = null;
    }
  }

  void _checkEnd(DateTime now) {
    final mean = _meanSince(now.subtract(cryMeanWindow), now);
    if (mean != null && mean < threshold) {
      _belowSince ??= now;
      if (now.difference(_belowSince!) >= cryEndBelow) {
        _crying = false;
        _belowSince = null;
      }
    } else {
      _belowSince = null;
    }
  }

  double? _meanSince(DateTime from, DateTime to) {
    var sum = 0.0;
    var count = 0;
    for (final sample in _samples) {
      if (sample.at.isBefore(from)) continue;
      if (sample.at.isAfter(to)) continue;
      sum += sample.score;
      count += 1;
    }
    if (count == 0) return null;
    return sum / count;
  }

  void _trim(DateTime now) {
    final keepFrom = now.subtract(cryEndBelow + cryMeanWindow);
    _samples.removeWhere((sample) => sample.at.isBefore(keepFrom));
  }
}

class _TimedScore {
  const _TimedScore({required this.at, required this.score});

  final DateTime at;
  final double score;
}