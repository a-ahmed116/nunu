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
  DateTime? _darkSince;
  DateTime? _lightSince;
  DateTime? _glowOnSince;
  DateTime? _glowOffSince;
  bool? _prevRoomDark;
  bool? _prevRoomLight;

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
    if (!on) {
      _glowOn = false;
      _glowOnSince = null;
      _glowOffSince = null;
    }
  }

  void onLuma(int mean) {
    final now = clock.now();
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

  void _updateRoom(int mean, DateTime now) {
    if (mean < nightDarkMean) {
      _darkSince ??= now;
      if (now.difference(_darkSince!) >= nightDarkHold) {
        _roomDark = true;
        _roomLight = false;
        _lightSince = null;
      }
    } else {
      _darkSince = null;
    }
    if (!_torchOn && mean > nightLightMean) {
      _lightSince ??= now;
      if (now.difference(_lightSince!) >= nightLightHold) {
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
    if (_prevRoomDark != null && _prevRoomDark != _roomDark) {
      _hasManual = false;
    }
    if (_prevRoomLight != null && _prevRoomLight != _roomLight) {
      _hasManual = false;
    }
    _prevRoomDark = _roomDark;
    _prevRoomLight = _roomLight;
  }

  void _updateGlow(int mean, DateTime now) {
    if (!_nightOn || _torchOn) {
      _glowOn = false;
      _glowOnSince = null;
      _glowOffSince = null;
      return;
    }
    if (_glowOn) {
      if (mean > nightGlowOffMean) {
        _glowOffSince ??= now;
        if (now.difference(_glowOffSince!) >= nightGlowHold) {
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
      if (now.difference(_glowOnSince!) >= nightGlowHold) {
        _glowOn = true;
        _glowOnSince = null;
      }
    } else {
      _glowOnSince = null;
    }
  }

}