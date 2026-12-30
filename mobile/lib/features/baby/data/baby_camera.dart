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

  Future<void>? _busy;
  Timer? _check;
  Timer? _torchTimer;
  var _wanted = false;
  Duration? _faultSince;
  var cameraOk = true;
  var micOk = true;
  var torchOn = false;
  var torchAvailable = false;
  void Function()? onChange;
  void Function(bool on)? onTorch;
  Future<void> Function()? onReopened;
  bool Function()? canReopen;
  var _parentsWatching = false;

  CapturedMedia? get current => capture.current;

  Future<void> ensureOpen() {
    _wanted = true;
    return _enqueue(() => _open(relink: false));
  }

  Future<void> _enqueue(Future<void> Function() work) {
    final run = (_busy ?? Future<void>.value()).then((_) => work());
    _busy = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _open({required bool relink}) async {
    if (!_wanted || capture.current != null) return;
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
      if (!relink) {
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
      if (relink) await onReopened?.call();
    } catch (_) {
      cameraOk = false;
      micOk = false;
      _faultSince ??= clock.uptime();
      onChange?.call();
      _arm(_retryWait(threw: true));
    }
  }

  Duration _retryWait({bool threw = false}) {
    final since = _faultSince;
    if (since != null && clock.uptime() - since >= cameraDeadSlowAfter) {
      return cameraDeadSlowEvery;
    }
    return threw ? cameraRetryEvery : cameraDeadAfter;
  }

  void _arm(Duration wait) {
    _check?.cancel();
    if (!_wanted) return;
    _check = clock.once(wait, () {
      _check = null;
      unawaited(_enqueue(_look));
    });
  }

  Future<void> _look() async {
    if (!_wanted || (cameraOk && micOk)) return;
    var threw = false;
    if (capture.current == null) {
      await _open(relink: true);
      threw = capture.current == null;
    } else if (canReopen?.call() == true) {
      cameraOk = false;
      micOk = false;
      _setTorchOn(false);
      await capture.close();
      if (!_wanted) return;
      await guardNativeVoid(native.stopAnalysis);
      if (!_wanted) return;
      await _open(relink: true);
      threw = capture.current == null;
    }
    if (!_wanted || (cameraOk && micOk)) return;
    _arm(_retryWait(threw: threw));
  }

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
    _clearIfWell();
  }

  void onLoudness() {
    if (!micOk) {
      micOk = true;
      onChange?.call();
    }
    _clearIfWell();
  }

  void onCameraStopped() {
    cameraOk = false;
    onChange?.call();
    _noteFault();
  }

  void onMicStopped() {
    micOk = false;
    onChange?.call();
    _noteFault();
  }

  void _noteFault() {
    if (!_wanted) return;
    _faultSince ??= clock.uptime();
    if (_check != null) return;
    _arm(_retryWait());
  }

  void _clearIfWell() {
    if (!cameraOk || !micOk) return;
    _faultSince = null;
    _check?.cancel();
    _check = null;
  }

  Future<void> close() async {
    _wanted = false;
    _check?.cancel();
    _check = null;
    _faultSince = null;
    _torchTimer?.cancel();
    _torchTimer = null;
    _setTorchOn(false);
    await _enqueue(() async {
      await capture.setTorch(false);
      await guardNativeVoid(native.stopAnalysis);
      await capture.close();
    });
  }
}
