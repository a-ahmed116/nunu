import '../../../core/time/clock.dart';

const Duration nightDarkHold = Duration(seconds: 3);
const Duration nightLightHold = Duration(seconds: 5);
const Duration nightGlowHold = Duration(seconds: 5);
const int nightDarkMean = 40;
const int nightLightMean = 75;
const int nightGlowOnMean = 14;
const int nightGlowOffMean = 60;

class NightDeciderState {
  const NightDeciderState({
    required this.nightOn,
    required this.glowOn,
    required this.roomDark,
    required this.roomLight,
  });

  final bool nightOn;
  final bool glowOn;
  final bool roomDark;
  final bool roomLight;
}

class NightDecider {
  NightDecider(this.clock);

  final Clock clock;
  var _autoNight = true;
  var _nightOn = false;
  var _glowOn = false;
  var _roomDark = false;
  var _roomLight = false;
  var _manualNight = false;
  var _hasManual = false;
  var _torchOn = false;
  var _manualRoomDark = false;
  var _manualRoomLight = false;
  Duration? _darkSince;
  Duration? _lightSince;
  Duration? _glowOnSince;
  Duration? _glowOffSince;

  NightDeciderState get state => NightDeciderState(
        nightOn: _nightOn,
        glowOn: _glowOn,
        roomDark: _roomDark,
        roomLight: _roomLight,
      );

  void setAutoNight(bool value) {
    _autoNight = value;
  }

  void setTorch(bool on) {
    _torchOn = on;
    if (on) {
      _glowOn = false;
      _glowOnSince = null;
      _glowOffSince = null;
    }
  }

  void setManualNight(bool on) {
    _hasManual = true;
    _manualNight = on;
    _nightOn = on;
    _manualRoomDark = _roomDark;
    _manualRoomLight = _roomLight;
    if (!on) {
      _glowOn = false;
      _glowOnSince = null;
      _glowOffSince = null;
    }
  }

  void onLuma(int mean) {
    final now = clock.uptime();
    _updateRoom(mean, now);
    _applyManualRelease();
    if (_hasManual) {
      _nightOn = _manualNight;
    } else if (_autoNight) {
      if (_roomDark) _nightOn = true;
      if (_roomLight) {
        _nightOn = false;
        _glowOn = false;
        _glowOnSince = null;
        _glowOffSince = null;
      }
    }
    _updateGlow(mean, now);
  }

  void _updateRoom(int mean, Duration now) {
    if (mean < nightDarkMean) {
      _darkSince ??= now;
      if (now - _darkSince! >= nightDarkHold) {
        _roomDark = true;
        _roomLight = false;
        _lightSince = null;
      }
    } else {
      _darkSince = null;
    }
    if (!_torchOn && mean > nightLightMean) {
      _lightSince ??= now;
      if (now - _lightSince! >= nightLightHold) {
        _roomLight = true;
        _roomDark = false;
        _darkSince = null;
      }
    } else {
      _lightSince = null;
    }
  }

  void _applyManualRelease() {
    if (!_hasManual) return;
    if (_roomDark != _manualRoomDark || _roomLight != _manualRoomLight) {
      _hasManual = false;
    }
  }

  void _updateGlow(int mean, Duration now) {
    if (!_nightOn || _torchOn) {
      _glowOn = false;
      _glowOnSince = null;
      _glowOffSince = null;
      return;
    }
    if (_glowOn) {
      if (mean > nightGlowOffMean) {
        _glowOffSince ??= now;
        if (now - _glowOffSince! >= nightGlowHold) {
          _glowOn = false;
          _glowOffSince = null;
        }
      } else {
        _glowOffSince = null;
      }
      return;
    }
    if (mean < nightGlowOnMean) {
      _glowOnSince ??= now;
      if (now - _glowOnSince! >= nightGlowHold) {
        _glowOn = true;
        _glowOnSince = null;
      }
    } else {
      _glowOnSince = null;
    }
  }
}
