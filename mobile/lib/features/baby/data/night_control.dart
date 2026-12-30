import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../domain/night_decider.dart';
import '../domain/scene_quiet.dart';
import 'baby_camera.dart';

class NightControl {
  NightControl({
    required this.clock,
    required this.native,
    required this.camera,
    required this.scene,
  }) : decider = NightDecider(clock);

  final Clock clock;
  final NunuNative native;
  final BabyCamera camera;
  final SceneQuiet scene;
  NightDecider decider;

  void reset() {
    _generation += 1;
    decider = NightDecider(clock);
    _appliedNight = false;
    _appliedGlow = false;
    _wishNight = false;
    _wishGlow = false;
  }

  var _generation = 0;
  var _applying = false;
  var _appliedNight = false;
  var _appliedGlow = false;
  var _wishNight = false;
  var _wishGlow = false;
  void Function()? onChange;

  NightDeciderState get state => decider.state;

  void setAutoNight(bool value) => decider.setAutoNight(value);

  void setManualNight(bool on) {
    decider.setManualNight(on);
    _queue();
  }

  void setTorch(bool on) => decider.setTorch(on);

  void onLuma(int mean, {int? seen}) {
    decider.onLuma(mean, seen: seen);
    camera.onLuma();
    _queue();
  }

  void _queue() {
    _wishNight = decider.state.nightOn;
    _wishGlow = decider.state.glowOn;
    if (_applying) return;
    if (_wishNight == _appliedNight && _wishGlow == _appliedGlow) {
      onChange?.call();
      return;
    }
    _apply();
  }

  Future<void> _apply() async {
    final generation = _generation;
    _applying = true;
    try {
      while (_wishNight != _appliedNight || _wishGlow != _appliedGlow) {
        final night = _wishNight;
        final glow = _wishGlow;
        await guardNativeVoid(() => native.setNightProcessing(night));
        if (generation != _generation) return;
        if (night != _appliedNight) {
          await _setExposure(night);
          if (generation != _generation) return;
        }
        await guardNativeVoid(
          () => native.setScreenBrightness(glow ? 0.35 : null),
        );
        if (generation != _generation) return;
        _appliedNight = night;
        _appliedGlow = glow;
        _wishNight = decider.state.nightOn;
        _wishGlow = decider.state.glowOn;
      }
    } finally {
      _applying = false;
      onChange?.call();
    }
  }

  Future<void> restoreExposure() async {
    if (!decider.state.nightOn) return;
    await guardNativeVoid(() => native.setNightProcessing(true));
    await _setExposure(true);
  }

  Future<void> _setExposure(bool night) async {
    final exposure = await guardNative(() => native.setNightExposure(night));
    if (exposure == true) scene.markChange();
    if (camera.torchOn) await camera.setTorch(true);
  }

  Future<void> close() async {
    _generation += 1;
    _wishNight = false;
    _wishGlow = false;
    await guardNativeVoid(() => native.setNightProcessing(false));
    await guardNative(() => native.setNightExposure(false));
    await guardNativeVoid(() => native.setScreenBrightness(null));
    _appliedNight = false;
    _appliedGlow = false;
  }
}
