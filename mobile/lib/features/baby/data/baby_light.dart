import 'package:nunu_native/nunu_native.dart';

import 'baby_capture.dart';

const lightMin = 0.05;
const lightMax = 1.0;

double lampBrightness(double level) {
  final t = level.clamp(lightMin, lightMax);
  return 0.05 + (t - lightMin) * (0.95 / (lightMax - lightMin));
}

bool lightLevelOk(double level) =>
    level.isFinite && level >= lightMin && level <= lightMax;

class BabyLight {
  BabyLight({required this.capture, required this.native});

  final BabyCapture capture;
  final NunuNative native;

  var adjustable = false;
  var hasFlash = false;
  var flashOn = false;
  var lampOn = false;
  var level = 0.1;
  double? lampLevelNow;

  bool get on => flashOn || lampOn;

  var _wantOn = false;
  var _wantLevel = 0.1;
  var _attempt = 0;
  var _doneAttempt = 0;
  Future<void>? _running;

  bool get _caughtUp => _doneAttempt == _attempt;

  Future<void> prepare() async {
    try {
      adjustable = await native.isTorchAdjustable();
    } catch (_) {
      adjustable = false;
    }
    hasFlash = await capture.hasTorch();
  }

  Future<void> set(bool wantOn, double wantLevel) {
    if (!lightLevelOk(wantLevel)) wantLevel = _wantLevel;
    _wantOn = wantOn;
    _wantLevel = wantLevel;
    level = wantLevel;
    _attempt += 1;
    return _kick();
  }

  Future<void> clear() {
    _wantOn = false;
    _attempt += 1;
    return _kick();
  }

  Future<void> _kick() async {
    while (!_caughtUp) {
      final run = _running ??= _run();
      await run;
    }
  }

  Future<void> _run() async {
    try {
      while (_doneAttempt != _attempt) {
        final attempt = _attempt;
        final wantOn = _wantOn;
        final wantLevel = _wantLevel;
        await _apply(wantOn, wantLevel);
        _doneAttempt = attempt;
      }
    } finally {
      _running = null;
    }
  }

  Future<void> _apply(bool wantOn, double wantLevel) async {
    level = wantLevel;
    if (!wantOn) {
      await _off();
      return;
    }
    if (adjustable) {
      await _lamp(false);
      flashOn = await _nativeLevel(wantLevel);
      return;
    }
    if (hasFlash) {
      await _lamp(false);
      flashOn = await _captureTorch(true, 1);
      return;
    }
    if (flashOn) {
      await _captureTorch(false, 0);
      flashOn = false;
    }
    await _lamp(true);
  }

  Future<void> _off() async {
    if (flashOn) {
      if (adjustable) {
        await _nativeLevel(0);
      } else {
        await _captureTorch(false, 0);
      }
      flashOn = false;
    }
    await _lamp(false);
  }

  Future<bool> _nativeLevel(double level) async {
    try {
      return await native.setTorchLevel(level);
    } catch (_) {
      return false;
    }
  }

  Future<bool> _captureTorch(bool on, double level) async {
    try {
      return await capture.setTorch(on, level: level);
    } catch (_) {
      return false;
    }
  }

  Future<void> _lamp(bool want) async {
    lampOn = want;
    lampLevelNow = want ? lampBrightness(level) : null;
  }
}
