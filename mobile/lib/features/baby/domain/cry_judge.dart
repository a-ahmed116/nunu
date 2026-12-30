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
const Duration cryStartCover = Duration(milliseconds: 1800);
const int cryStartMinSamples = 3;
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
  Duration? _belowSince;
  Duration? _lastScoreAt;

  bool get crying => _crying;

  double get threshold => cryScoreThresholds[platform]![sensitivity]!;

  void addScore(double score) {
    final now = clock.uptime();
    _lastScoreAt = now;
    _samples.add(_TimedScore(at: now, score: score));
    _trim(now);
    _evaluate(now);
  }

  void tick() {
    final now = clock.uptime();
    final last = _lastScoreAt;
    if (_crying && last != null && now - last >= cryEndBelow) {
      _crying = false;
      _belowSince = null;
      return;
    }
    _evaluate(now);
  }

  void _evaluate(Duration now) {
    if (_crying) {
      _checkEnd(now);
    } else {
      _checkStart(now);
    }
  }

  void _checkStart(Duration now) {
    if (!_coversStart(now)) return;
    final mean = _meanSince(now - cryMeanWindow, now);
    if (mean != null && mean >= threshold) {
      _crying = true;
      _belowSince = null;
    }
  }

  void _checkEnd(Duration now) {
    final mean = _meanSince(now - cryMeanWindow, now);
    if (mean != null && mean < threshold) {
      _belowSince ??= now;
      if (now - _belowSince! >= cryEndBelow) {
        _crying = false;
        _belowSince = null;
      }
    } else {
      _belowSince = null;
    }
  }

  bool _coversStart(Duration now) {
    final from = now - cryMeanWindow;
    final inWindow = _samples.where((sample) => sample.at >= from).toList();
    if (inWindow.length < cryStartMinSamples) return false;
    return inWindow.last.at - inWindow.first.at >= cryStartCover;
  }

  double? _meanSince(Duration from, Duration to) {
    var sum = 0.0;
    var count = 0;
    for (final sample in _samples) {
      if (sample.at < from) continue;
      if (sample.at > to) continue;
      sum += sample.score;
      count += 1;
    }
    if (count == 0) return null;
    return sum / count;
  }

  void _trim(Duration now) {
    final keepFrom = now - cryEndBelow - cryMeanWindow;
    _samples.removeWhere((sample) => sample.at < keepFrom);
  }
}

class _TimedScore {
  const _TimedScore({required this.at, required this.score});

  final Duration at;
  final double score;
}
