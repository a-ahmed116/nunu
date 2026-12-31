import '../../../core/time/clock.dart';

const Duration nightDarkHold = Duration(seconds: 3);
const Duration nightLightHold = Duration(seconds: 5);
const Duration nightGlowHold = Duration(seconds: 5);
const int nightDarkMean = 40;
const int nightLightMean = 75;
const int nightGlowOnMean = 14;
const int nightGlowOffMean = 60;

enum Room { unknown, dark, light }

class Hold {
  Duration? since;

  void clear() => since = null;

  bool reached(Duration now, Duration hold) {
    since ??= now;
    return now - since! >= hold;
  }
}

class NightDeciderState {
  const NightDeciderState({
    required this.nightOn,
    required this.glowOn,
    required this.room,
  });

  final bool nightOn;
  final bool glowOn;
  final Room room;

  bool get roomDark => room == Room.dark;
  bool get roomLight => room == Room.light;
}

class NightDecider {
  NightDecider(this.clock);

  final Clock clock;
  var _autoNight = true;
  var _nightOn = false;
  var _glowOn = false;
  var _room = Room.unknown;
  bool? _manualNight;
  var _torchOn = false;
  Room? _manualRoom;
  final _dark = Hold();
  final _light = Hold();
  final _glowOnHold = Hold();
  final _glowOffHold = Hold();

  NightDeciderState get state => NightDeciderState(
        nightOn: _nightOn,
        glowOn: _glowOn,
        room: _room,
      );

  void setAutoNight(bool value) {
    _autoNight = value;
  }

  void setTorch(bool on) {
    _torchOn = on;
    if (on) {
      _glowOn = false;
      _glowOnHold.clear();
      _glowOffHold.clear();
    }
  }

  void setManualNight(bool on) {
    _manualNight = on;
    _nightOn = on;
    _manualRoom = _room;
    if (!on) {
      _glowOn = false;
      _glowOnHold.clear();
      _glowOffHold.clear();
    }
  }

  void onLuma(int mean, {int? seen}) {
    final now = clock.uptime();
    _updateRoom(mean, now);
    _applyManualRelease();
    final manual = _manualNight;
    if (manual != null) {
      _nightOn = manual;
    } else if (_autoNight) {
      if (_room == Room.dark) _nightOn = true;
      if (_room == Room.light) {
        _nightOn = false;
        _glowOn = false;
        _glowOnHold.clear();
        _glowOffHold.clear();
      }
    }
    _updateGlow(seen ?? mean, now);
  }

  void _updateRoom(int mean, Duration now) {
    if (mean < nightDarkMean) {
      if (_dark.reached(now, nightDarkHold)) {
        _room = Room.dark;
        _light.clear();
      }
    } else {
      _dark.clear();
    }
    if (!_torchOn && mean > nightLightMean) {
      if (_light.reached(now, nightLightHold)) {
        _room = Room.light;
        _dark.clear();
      }
    } else {
      _light.clear();
    }
  }

  void _applyManualRelease() {
    if (_manualNight == null) return;
    if (_room != _manualRoom) _manualNight = null;
  }

  void _updateGlow(int mean, Duration now) {
    if (!_nightOn || _torchOn) {
      _glowOn = false;
      _glowOnHold.clear();
      _glowOffHold.clear();
      return;
    }
    if (_glowOn) {
      if (mean > nightGlowOffMean) {
        if (_glowOffHold.reached(now, nightGlowHold)) {
          _glowOn = false;
          _glowOffHold.clear();
        }
      } else {
        _glowOffHold.clear();
      }
      return;
    }
    if (mean < nightGlowOnMean) {
      if (_glowOnHold.reached(now, nightGlowHold)) {
        _glowOn = true;
        _glowOnHold.clear();
      }
    } else {
      _glowOnHold.clear();
    }
  }
}
