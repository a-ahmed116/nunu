import 'dart:async';

import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import 'baby_capture.dart';

const Duration torchLimit = Duration(seconds: 60);
const Duration cameraRetryEvery = Duration(seconds: 5);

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
  Future<void> Function(CapturedMedia media)? onVideoSwapped;
  Future<void> Function()? onReopened;
  var _needsRelink = false;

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
      cameraOk = true;
      micOk = true;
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

  void _scheduleRetry() {
    _retry?.cancel();
    if (!_wanted) return;
    _retry = clock.once(cameraRetryEvery, () {
      if (!_wanted) return;
      _opening = null;
      unawaited(ensureOpen());
    });
  }

  Future<bool> swapVideo({required int fps}) async {
    final wasTorch = torchOn;
    try {
      final opened = await capture.swapVideo(fps: fps);
      if (!_wanted) {
        await capture.stopReplacedVideo();
        return false;
      }
      final video = opened.videoTrackId;
      if (video != null) {
        await guardNativeVoid(() => native.moveAnalysisToVideoTrack(video));
      }
      await onVideoSwapped?.call(opened);
      await capture.stopReplacedVideo();
      if (wasTorch) await setTorch(true);
      cameraOk = true;
      onChange?.call();
      return true;
    } catch (_) {
      cameraOk = false;
      _needsRelink = true;
      onChange?.call();
      _scheduleRetry();
      return false;
    }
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
  }

  void onLoudness() {
    if (!micOk) {
      micOk = true;
      onChange?.call();
    }
  }

  void onCameraStopped() {
    cameraOk = false;
    onChange?.call();
  }

  void onMicStopped() {
    micOk = false;
    onChange?.call();
  }

  Future<void> close() async {
    _wanted = false;
    _retry?.cancel();
    _retry = null;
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
