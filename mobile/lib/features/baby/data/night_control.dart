import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../domain/night_decider.dart';
import '../domain/scene_quiet.dart';
import 'baby_camera.dart';

const dimBrightness = 0.0;
const glowBrightness = 0.35;

typedef NightWish = ({bool night, bool glow, bool dimmed, double? lamp});

const NightWish nightIdle = (
  night: false,
  glow: false,
  dimmed: false,
  lamp: null,
);

double? screenBrightness(NightWish wish) {
  if (wish.lamp != null) return wish.lamp;
  if (wish.glow) return glowBrightness;
  if (wish.dimmed) return dimBrightness;
  return null;
}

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
    _watching = false;
    _applied = nightIdle;
    _wish = nightIdle;
  }

  var _generation = 0;
  var _watching = false;
  var _applying = false;
  var _applied = nightIdle;
  var _wish = nightIdle;
  void Function()? onChange;

  NightDeciderState get state => decider.state;

  void setAutoNight(bool value) => decider.setAutoNight(value);

  void setManualNight(bool on) {
    decider.setManualNight(on);
    _queue();
  }

  void setWatching(bool watching) {
    _watching = watching;
    _queue();
  }

  void setTorch(bool on) => decider.setTorch(on);

  void setDimmed(bool dimmed) {
    _wish = (
      night: _wish.night,
      glow: _wish.glow,
      dimmed: dimmed,
      lamp: _wish.lamp,
    );
    _queue();
  }

  void setLamp(double? lamp) {
    _wish = (
      night: _wish.night,
      glow: _wish.glow,
      dimmed: _wish.dimmed,
      lamp: lamp,
    );
    _queue();
  }

  void onLuma(int mean, {int? seen}) {
    decider.onLuma(mean, seen: seen);
    camera.onLuma();
    _queue();
  }

  void _queue() {
    _wish = (
      night: decider.state.nightOn,
      glow: _watching && decider.state.glowOn,
      dimmed: _wish.dimmed,
      lamp: _wish.lamp,
    );
    if (_applying) return;
    if (_wish == _applied) {
      onChange?.call();
      return;
    }
    _apply();
  }

  Future<void> _apply() async {
    final generation = _generation;
    _applying = true;
    try {
      while (_wish != _applied) {
        final wish = _wish;
        await guardNativeVoid(() => native.setNightProcessing(wish.night));
        if (generation != _generation) return;
        if (wish.night != _applied.night) {
          await _setExposure(wish.night);
          if (generation != _generation) return;
        }
        await guardNativeVoid(
          () => native.setScreenBrightness(screenBrightness(wish)),
        );
        if (generation != _generation) return;
        _applied = wish;
        _wish = (
          night: decider.state.nightOn,
          glow: _watching && decider.state.glowOn,
          dimmed: _wish.dimmed,
          lamp: _wish.lamp,
        );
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
  }

  Future<void> close() async {
    _generation += 1;
    _watching = false;
    _wish = nightIdle;
    await guardNativeVoid(() => native.setNightProcessing(false));
    await guardNative(() => native.setNightExposure(false));
    await guardNativeVoid(() => native.setScreenBrightness(null));
    _applied = nightIdle;
  }
}
