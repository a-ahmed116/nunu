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
  Timer? _later;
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
  var _awaitingOpen = false;
  Duration? _deadRetrySince;

  CapturedMedia? get current => capture.current;

  Future<void> ensureOpen() {
    _wanted = true;
    if (_recovering && _opening == null) {
      _later?.cancel();
      _later = null;
    }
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
      if (!_wanted) {
        await capture.close();
        return;
      }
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
        if (!_wanted) return;
      }
      onChange?.call();
      if (_needsRelink) {
        _needsRelink = false;
        await onReopened?.call();
      }
      _awaitingOpen = false;
    } catch (_) {
      cameraOk = false;
      micOk = false;
      _opening = null;
      _needsRelink = true;
      onChange?.call();
      _awaitingOpen = true;
      _tryAgain(_retryWait());
    }
  }

  Duration _retryWait() {
    final since = _deadRetrySince;
    if (since == null) return cameraRetryEvery;
    return clock.uptime() - since < cameraDeadSlowAfter
        ? cameraRetryEvery
        : cameraDeadSlowEvery;
  }

  void _tryAgain(Duration wait) {
    _later?.cancel();
    if (!_wanted) return;
    _later = clock.once(wait, () {
      _later = null;
      unawaited(_onLater());
    });
  }

  Future<void> _onLater() async {
    if (!_wanted) return;
    if (_awaitingOpen) {
      if (_opening != null) return;
      await ensureOpen();
      return;
    }
    await _onDeadDue();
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
    if (_later != null || _recovering) return;
    _tryAgain(cameraDeadAfter);
  }

  void _clearDeadIfWell() {
    if (!cameraOk || !micOk) return;
    _recovering = false;
    _awaitingOpen = false;
    _deadRetrySince = null;
    _later?.cancel();
    _later = null;
  }

  Future<void> _onDeadDue() async {
    if (!_wanted || (cameraOk && micOk)) return;
    if (canReopen?.call() != true) {
      _tryAgain(cameraRetryEvery);
      return;
    }
    await _reopenDead();
  }

  Future<void> _reopenDead() async {
    if (!_wanted || (cameraOk && micOk)) return;
    _recovering = true;
    _needsRelink = true;
    cameraOk = false;
    micOk = false;
    _opening = null;
    _setTorchOn(false);
    await capture.close();
    if (!_wanted) return;
    await guardNativeVoid(native.stopAnalysis);
    if (!_wanted) return;
    _deadRetrySince ??= clock.uptime();
    _awaitingOpen = true;
    _tryAgain(_retryWait());
  }

  Future<void> close() async {
    _wanted = false;
    _later?.cancel();
    _later = null;
    _awaitingOpen = false;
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
