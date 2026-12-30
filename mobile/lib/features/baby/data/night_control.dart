import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../domain/night_decider.dart';
import 'baby_camera.dart';

class NightControl {
  NightControl({
    required this.clock,
    required this.native,
    required this.camera,
  }) : decider = NightDecider(clock);

  final Clock clock;
  final NunuNative native;
  final BabyCamera camera;
  NightDecider decider;

  void reset() {
    decider = NightDecider(clock);
    _appliedNight = false;
    _appliedGlow = false;
    _nightTrack = false;
    _wishNight = false;
    _wishGlow = false;
  }

  var _applying = false;
  var _appliedNight = false;
  var _appliedGlow = false;
  var _nightTrack = false;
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

  void retryTrack() {
    if (!_appliedNight) return;
    _nightTrack = false;
    _appliedNight = false;
    _queue();
  }

  void onLuma(int mean) {
    decider.onLuma(mean);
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
    _applying = true;
    try {
      while (_wishNight != _appliedNight || _wishGlow != _appliedGlow) {
        final night = _wishNight;
        final glow = _wishGlow;
        await guardNativeVoid(() => native.setNightProcessing(night));
        final exposure = await guardNative(() => native.setNightExposure(night));
        if (night && exposure == false && !_nightTrack) {
          if (!camera.cameraOk) {
            _appliedNight = night;
            _appliedGlow = glow;
            break;
          }
          final ok = await camera.swapVideo(fps: 10);
          if (!ok) {
            _appliedNight = night;
            _appliedGlow = glow;
            break;
          }
          _nightTrack = true;
        } else if (!night && _nightTrack) {
          if (!camera.cameraOk) {
            _appliedNight = night;
            _appliedGlow = glow;
            break;
          }
          final ok = await camera.swapVideo(fps: 24);
          if (!ok) {
            _appliedNight = night;
            _appliedGlow = glow;
            break;
          }
          _nightTrack = false;
        }
        await guardNativeVoid(
          () => native.setScreenBrightness(glow ? 0.35 : null),
        );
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

  Future<void> close() async {
    _wishNight = false;
    _wishGlow = false;
    await guardNativeVoid(() => native.setNightProcessing(false));
    await guardNative(() => native.setNightExposure(false));
    await guardNativeVoid(() => native.setScreenBrightness(null));
    _appliedNight = false;
    _appliedGlow = false;
    _nightTrack = false;
  }
}
