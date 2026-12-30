import 'dart:async';

import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import 'baby_capture.dart';

const Duration torchLimit = Duration(seconds: 60);
const Duration cameraRetryEvery = Duration(seconds: 5);
const Duration cameraDeadAfter = Duration(seconds: 10);
const Duration cameraDeadSlowAfter = Duration(minutes: 1);
const Duration cameraDeadSlowEvery = Duration(seconds: 60);

class BabyCamera {
  BabyCamera({
    required this.clock,
    required this.capture,
    required this.native,
  });

  final Clock clock;
  final BabyCapture capture;
  final NunuNative native;

  Future<void>? _opening;
  Timer? _torchTimer;
  Timer? _retry;
  var _wanted = false;
  var cameraOk = true;
  var micOk = true;
  var torchOn = false;
  var torchAvailable = false;
  void Function()? onChange;
  void Function(bool on)? onTorch;
  Future<void> Function()? onReopened;
  bool Function()? canReopen;
  var _needsRelink = false;
  var _recovering = false;
  Timer? _deadTimer;
  Duration? _deadRetrySince;

  CapturedMedia? get current => capture.current;

  Future<void> ensureOpen() {
    _wanted = true;
    return _opening ??= _open();
  }

  Future<void> _open() async {
    try {
      final opened = await capture.open();
      if (!_wanted) {
        await capture.close();
        return;
      }
      torchAvailable = await capture.hasTorch();
      if (!_recovering) {
        cameraOk = true;
        micOk = true;
      }
      final video = opened.videoTrackId;
      final audio = opened.audioTrackId;
      if (video != null && audio != null) {
        await guardNativeVoid(
          () => native.startAnalysis(videoTrackId: video, audioTrackId: audio),
        );
      }
      onChange?.call();
      if (_needsRelink) {
        _needsRelink = false;
        await onReopened?.call();
      }
    } catch (_) {
      cameraOk = false;
      micOk = false;
      _opening = null;
      _needsRelink = true;
      onChange?.call();
      _scheduleRetry();
    }
  }

  Duration _retryWait() {
    final since = _deadRetrySince;
    if (since == null) return cameraRetryEvery;
    return clock.uptime() - since < cameraDeadSlowAfter
        ? cameraRetryEvery
        : cameraDeadSlowEvery;
  }

  void _scheduleRetry() {
    _retry?.cancel();
    if (!_wanted) return;
    _retry = clock.once(_retryWait(), () {
      if (!_wanted) return;
      _opening = null;
      unawaited(ensureOpen());
    });
  }

  var _parentsWatching = false;

  void setWatching(bool watching) {
    _parentsWatching = watching;
    if (!watching && torchOn) {
      unawaited(setTorch(false));
    }
  }

  Future<void> setTorch(bool on) async {
    _torchTimer?.cancel();
    _torchTimer = null;
    if (on && _parentsWatching) {
      final ok = await capture.setTorch(true);
      _setTorchOn(ok);
      if (ok) {
        _torchTimer = clock.once(torchLimit, () {
          unawaited(setTorch(false));
        });
      }
    } else {
      await capture.setTorch(false);
      _setTorchOn(false);
    }
    onChange?.call();
  }

  void _setTorchOn(bool on) {
    if (torchOn == on) return;
    torchOn = on;
    onTorch?.call(on);
  }

  void onLuma() {
    if (!cameraOk) {
      cameraOk = true;
      onChange?.call();
    }
    _clearDeadIfWell();
  }

  void onLoudness() {
    if (!micOk) {
      micOk = true;
      onChange?.call();
    }
    _clearDeadIfWell();
  }

  void onCameraStopped() {
    cameraOk = false;
    onChange?.call();
    _noteDead();
  }

  void onMicStopped() {
    micOk = false;
    onChange?.call();
    _noteDead();
  }

  void _noteDead() {
    _deadTimer ??= clock.once(cameraDeadAfter, _onDeadDue);
  }

  void _clearDeadIfWell() {
    if (!cameraOk || !micOk) return;
    _recovering = false;
    _deadRetrySince = null;
    _deadTimer?.cancel();
    _deadTimer = null;
  }

  void _onDeadDue() {
    _deadTimer = null;
    if (!_wanted || (cameraOk && micOk)) return;
    if (canReopen?.call() != true) {
      _deadTimer = clock.once(cameraRetryEvery, _onDeadDue);
      return;
    }
    unawaited(_reopenDead());
  }

  Future<void> _reopenDead() async {
    if (!_wanted || (cameraOk && micOk)) return;
    _recovering = true;
    _needsRelink = true;
    cameraOk = false;
    micOk = false;
    _opening = null;
    await capture.close();
    await guardNativeVoid(native.stopAnalysis);
    _deadRetrySince ??= clock.uptime();
    final wait = _retryWait();
    _retry?.cancel();
    _retry = clock.once(wait, () {
      if (!_wanted) return;
      _opening = null;
      unawaited(() async {
        await ensureOpen();
        if (_wanted && (!cameraOk || !micOk)) {
          _deadTimer ??= clock.once(wait, _onDeadDue);
        }
      }());
    });
  }

  Future<void> close() async {
    _wanted = false;
    _retry?.cancel();
    _retry = null;
    _deadTimer?.cancel();
    _deadTimer = null;
    _recovering = false;
    _deadRetrySince = null;
    _torchTimer?.cancel();
    _torchTimer = null;
    _setTorchOn(false);
    final opening = _opening;
    if (opening != null) {
      try {
        await opening;
      } catch (_) {}
    }
    _opening = null;
    await capture.setTorch(false);
    await guardNativeVoid(native.stopAnalysis);
    await capture.close();
  }
}
