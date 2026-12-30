import 'package:nunu_native/nunu_native.dart';

import 'baby_capture.dart';

const lightMin = 0.05;
const lightMax = 1.0;
const lampUntil = 0.8;
const lampStayUntil = 0.75;

double lampBrightness(double level) {
  final t = level.clamp(lightMin, lampUntil);
  return 0.05 + (t - lightMin) * (0.95 / (lampUntil - lightMin));
}

bool lightLevelOk(double level) =>
    level.isFinite && level >= lightMin && level <= lightMax;

class BabyLight {
  BabyLight({required this.capture, required this.native});

  final BabyCapture capture;
  final NunuNative native;

  var adjustable = false;
  var hasFlash = false;
  var on = false;
  var flashOn = false;
  var lampOn = false;
  var level = 0.1;
  double? lampLevelNow;

  Future<void> prepare() async {
    try {
      adjustable = await native.isTorchAdjustable();
    } catch (_) {
      adjustable = false;
    }
    hasFlash = await capture.hasTorch();
  }

  Future<void> set(bool wantOn, double wantLevel) async {
    if (!lightLevelOk(wantLevel)) wantLevel = level;
    level = wantLevel;
    on = wantOn;
    if (!wantOn) {
      await clear();
      return;
    }
    if (adjustable) {
      await _lamp(false);
      flashOn = await _flash(true, level);
      return;
    }
    final flash =
        hasFlash && (flashOn ? level >= lampStayUntil : level >= lampUntil);
    if (flash) {
      await _lamp(false);
      flashOn = await _flash(true, 1);
      return;
    }
    if (flashOn) {
      await _flash(false, 0);
      flashOn = false;
    }
    await _lamp(true);
  }

  Future<void> clear() async {
    on = false;
    if (flashOn) {
      await _flash(false, 0);
      flashOn = false;
    }
    await _lamp(false);
  }

  Future<bool> _flash(bool want, double value) async {
    if (adjustable) return native.setTorchLevel(want ? value : 0);
    return capture.setTorch(want, level: want ? 1 : 0);
  }

  Future<void> _lamp(bool want) async {
    lampOn = want;
    lampLevelNow = want ? lampBrightness(level) : null;
  }
}
