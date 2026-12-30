import 'dart:async';

import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import 'baby_capture.dart';

const Duration torchLimit = Duration(seconds: 60);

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
  var cameraOk = true;
  var micOk = true;
  var torchOn = false;
  var torchAvailable = false;
  void Function()? onChange;
  Future<void> Function(CapturedMedia media)? onVideoSwapped;

  CapturedMedia? get current => capture.current;

  Future<void> ensureOpen() {
    return _opening ??= _open();
  }

  Future<void> _open() async {
    try {
      final opened = await capture.open();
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
    } catch (_) {
      cameraOk = false;
      micOk = false;
      _opening = null;
      onChange?.call();
    }
  }

  Future<bool> swapVideo({required int fps}) async {
    final wasTorch = torchOn;
    try {
      final opened = await capture.swapVideo(fps: fps);
      final video = opened.videoTrackId;
      if (video != null) {
        await guardNativeVoid(() => native.moveAnalysisToVideoTrack(video));
      }
      await onVideoSwapped?.call(opened);
      if (wasTorch) await setTorch(true, hold: _parentsWatching);
      cameraOk = true;
      onChange?.call();
      return true;
    } catch (_) {
      cameraOk = false;
      onChange?.call();
      return false;
    }
  }

  var _parentsWatching = false;

  void setWatching(bool watching) {
    _parentsWatching = watching;
    if (!watching && torchOn) {
      unawaited(setTorch(false, hold: false));
    }
  }

  Future<void> setTorch(bool on, {required bool hold}) async {
    _torchTimer?.cancel();
    _torchTimer = null;
    if (on && hold) {
      final ok = await capture.setTorch(true);
      torchOn = ok;
      if (ok) {
        _torchTimer = clock.once(torchLimit, () {
          unawaited(setTorch(false, hold: hold));
        });
      }
    } else {
      await capture.setTorch(false);
      torchOn = false;
    }
    onChange?.call();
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
    _torchTimer?.cancel();
    _torchTimer = null;
    torchOn = false;
    _opening = null;
    await capture.setTorch(false);
    await guardNativeVoid(native.stopAnalysis);
    await capture.close();
  }
}
