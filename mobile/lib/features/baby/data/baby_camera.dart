import 'dart:async';

import 'package:nunu_native/nunu_native.dart';

import '../../../core/diagnostics/diagnostics_log.dart';
import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../domain/baby_session_repository.dart';
import 'baby_capture.dart';
import 'baby_light.dart';
import 'mic_test.dart';

const Duration torchLimit = Duration(seconds: 60);
const Duration micWait = Duration(seconds: 2);
const Duration cameraRetryEvery = Duration(seconds: 5);
const Duration cameraDeadAfter = Duration(seconds: 10);
const Duration cameraDeadSlowAfter = Duration(minutes: 1);
const Duration cameraDeadSlowEvery = Duration(seconds: 60);

class BabyCamera {
  BabyCamera({required this.clock, required this.capture, required this.native})
    : light = BabyLight(capture: capture, native: native),
      _micTest = MicTest(clock);

  final Clock clock;
  final BabyCapture capture;
  final NunuNative native;
  final BabyLight light;
  final MicTest _micTest;
  Future<void>? _testing;
  var mic = BabyMic.checking;
  var microphoneAllowed = true;
  bool Function()? parentsPresent;

  Future<void>? _busy;
  Timer? _check;
  Timer? _resumeCheck;
  Timer? _torchTimer;
  var _wanted = false;
  Duration? _faultSince;
  var cameraOk = true;
  var micOk = true;
  var _micSilent = false;
  bool Function()? micNeeded;
  var torchOn = false;
  var torchAvailable = false;
  double get torchLevel => light.level;
  bool get lampOn => light.lampOn;
  double? get lampBrightness => light.lampLevelNow;
  var paused = false;
  var _stoppedWhilePaused = false;
  var _awaitingPicture = false;
  Duration? _openFrom;
  var _loggedPerm = false;
  var _loggedOpen = false;
  var _loggedStream = false;
  var _loggedPicture = false;
  var _flashRefreshed = false;
  Timer? _micWait;
  void Function()? onChange;
  void Function(bool on)? onTorch;
  Future<void> Function()? onReopened;
  bool Function()? canReopen;
  var _parentsWatching = false;

  CapturedMedia? get current => capture.current;

  bool get micAbsent {
    final media = capture.current;
    return media != null && media.audioTrackId == null;
  }

  bool get _micFine => micOk || micAbsent;

  Future<void> testMic() =>
      _testing ??= _testMic().whenComplete(() => _testing = null);

  void cancelMicTest() {
    _micWait?.cancel();
    _micWait = null;
    _micTest.cancel();
  }

  Future<void> _testMic() async {
    Future<bool?>? started;
    await _enqueue(() async {
      if (!_wanted || capture.current?.audioTrackId == null) return;
      if (parentsPresent?.call() == true) return;
      started = _micTest.start();
      try {
        await capture.listen();
        _micTest.recordingStarted();
      } catch (_) {
        _micTest.fail();
      }
    });
    final verdict = started;
    if (verdict == null) return;
    final heard = await verdict;
    await _enqueue(
      () => capture.stopListening(
        keepRecording: parentsPresent?.call() == true,
      ),
    );
    if (heard == null || !_wanted) return;
    _setMic(heard ? BabyMic.ok : BabyMic.silent);
  }

  void _setMic(BabyMic value) {
    mic = value;
    DiagnosticsLog.add('mic test ${value.name}');
    onChange?.call();
  }

  Future<void> retryMic({required bool allowed}) async {
    if (!_wanted || _testing != null) return;
    microphoneAllowed = allowed;
    if (!allowed) {
      _setMic(BabyMic.refused);
      return;
    }
    mic = BabyMic.checking;
    onChange?.call();
    await _enqueue(() async {
      if (!_wanted || (capture.current != null && !micAbsent)) return;
      await light.clear();
      _setTorchOn(false);
      await guardNativeVoid(native.stopAnalysis);
      await capture.close();
      _faultSince = null;
      await _open();
      await onReopened?.call();
    });
    await testMic();
  }

  void beginOpenClock() {
    _openFrom = clock.uptime();
    _loggedPerm = false;
    _loggedOpen = false;
    _loggedStream = false;
    _loggedPicture = false;
  }

  void notePermissions() {
    if (_loggedPerm) return;
    _loggedPerm = true;
    _logFromStart('camera perm');
  }

  void notePicture() {
    capture.notePicture();
    if (_loggedPicture) return;
    _loggedPicture = true;
    _logFromStart('camera picture');
  }

  void wakeAudio() => capture.wakeAudio();

  void _logFromStart(String name) {
    final from = _openFrom;
    if (from == null) return;
    DiagnosticsLog.add(
      '$name ${clock.uptime().inMilliseconds - from.inMilliseconds} ms',
    );
  }

  Future<void> ensureOpen() {
    _wanted = true;
    return _enqueue(_open);
  }

  Future<void> setPaused(bool value) => _enqueue(() => _setPaused(value));

  Future<void> _setPaused(bool value) async {
    if (paused == value) return;
    paused = value;
    if (value) {
      _resumeCheck?.cancel();
      _resumeCheck = null;
      _awaitingPicture = false;
      await light.clear();
      _setTorchOn(false);
      await capture.setVideoEnabled(false);
      onChange?.call();
      return;
    }
    await capture.setVideoEnabled(true);
    if (_stoppedWhilePaused || !cameraOk) {
      _stoppedWhilePaused = false;
      cameraOk = true;
      _awaitingPicture = true;
      _resumeCheck?.cancel();
      _resumeCheck = clock.once(cameraDeadAfter, () {
        _resumeCheck = null;
        if (!_awaitingPicture || paused) return;
        _awaitingPicture = false;
        onCameraStopped();
      });
    }
    onChange?.call();
  }

  Future<void> _enqueue(Future<void> Function() work) {
    final run = (_busy ?? Future<void>.value()).then((_) => work());
    _busy = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<void> _open() async {
    if (!_wanted || capture.current != null) return;
    final relink = _faultSince != null;
    _flashRefreshed = false;
    try {
      final opened = await capture.open(
        microphone: microphoneAllowed,
        onCamera: () {
          if (_loggedStream) return;
          _loggedStream = true;
          _logFromStart('camera stream');
          onChange?.call();
        },
        stillWanted: () => _wanted,
      );
      if (!_loggedOpen) {
        _loggedOpen = true;
        _logFromStart('camera open');
      }
      if (!_wanted) {
        await light.clear();
        await capture.close();
        return;
      }
      if (!relink) {
        cameraOk = true;
        micOk = true;
        _micSilent = false;
      }
      onChange?.call();
      await light.prepare();
      torchAvailable = true;
      if (!_wanted) {
        await light.clear();
        await capture.close();
        return;
      }
      if (paused) await capture.setVideoEnabled(false);
      final video = opened.videoTrackId;
      final audio = opened.audioTrackId;
      if (video != null) {
        await guardNativeVoid(
          () => native.startAnalysis(
            videoTrackId: video,
            audioTrackId: audio ?? '',
          ),
        );
        if (!_wanted) return;
      }
      if (audio == null) {
        micOk = false;
        _setMic(microphoneAllowed ? BabyMic.silent : BabyMic.refused);
      } else if (mic == BabyMic.checking) {
        _micWait?.cancel();
        _micWait = clock.once(micWait, () {
          _micWait = null;
          unawaited(testMic());
        });
      }
      onChange?.call();
      if (relink) await onReopened?.call();
    } catch (_) {
      cameraOk = false;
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
    if (!_wanted) return;
    final micWell = _micFine || micNeeded?.call() != true;
    if (micWell && (paused || cameraOk)) return;
    var threw = false;
    if (capture.current == null) {
      await _open();
      threw = capture.current == null;
    } else if (canReopen?.call() == true) {
      cameraOk = false;
      _setTorchOn(false);
      await light.clear();
      await capture.close();
      if (!_wanted) return;
      await guardNativeVoid(native.stopAnalysis);
      if (!_wanted) return;
      await _open();
      threw = capture.current == null;
    }
    if (!_wanted) return;
    if (paused ? _micFine : cameraOk && _micFine) return;
    _arm(_retryWait(threw: threw));
  }

  void setWatching(bool watching) {
    _parentsWatching = watching;
    if (!watching && torchOn) {
      unawaited(setTorch(false));
    }
  }

  Future<void> setTorch(bool on, {double? level}) async {
    _torchTimer?.cancel();
    _torchTimer = null;
    if (on && _parentsWatching && !paused) {
      await light.set(true, level ?? light.level);
      _setTorchOn(light.on);
      if (light.on) {
        _torchTimer = clock.once(torchLimit, () {
          unawaited(setTorch(false));
        });
      }
    } else {
      await light.clear();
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
    if (paused) return;
    if (_awaitingPicture) {
      _awaitingPicture = false;
      _resumeCheck?.cancel();
      _resumeCheck = null;
    }
    if (!cameraOk) {
      cameraOk = true;
      onChange?.call();
    }
    if (_micWait != null) {
      _micWait!.cancel();
      _micWait = null;
      unawaited(testMic());
    }
    if (!_flashRefreshed &&
        !light.adjustable &&
        !light.hasFlash &&
        capture.current != null) {
      _flashRefreshed = true;
      unawaited(_refreshFlash());
    }
    _clearIfWell();
  }

  Future<void> _refreshFlash() async {
    await light.prepare();
    if (_wanted) onChange?.call();
  }

  void onLoudness() {
    _micTest.heard();
    _micSilent = false;
    if (mic == BabyMic.silent) _setMic(BabyMic.ok);
    if (!micOk) {
      micOk = true;
      onChange?.call();
    }
    _clearIfWell();
  }

  void onCameraStopped() {
    if (paused) {
      _stoppedWhilePaused = true;
      return;
    }
    cameraOk = false;
    onChange?.call();
    _noteFault();
  }

  void onMicStopped() {
    _micSilent = true;
    checkMic();
  }

  void checkMic() {
    if (micAbsent || !_micSilent || micNeeded?.call() != true) return;
    if (micOk) {
      micOk = false;
      onChange?.call();
    }
    _noteFault();
  }

  void _noteFault() {
    if (!_wanted) return;
    _faultSince ??= clock.uptime();
    if (_check != null) return;
    _arm(_retryWait());
  }

  void _clearIfWell() {
    if (!cameraOk || !_micFine) return;
    _faultSince = null;
    _check?.cancel();
    _check = null;
  }

  Future<void> close() async {
    _wanted = false;
    capture.wakeAudio();
    _check?.cancel();
    _check = null;
    _resumeCheck?.cancel();
    _resumeCheck = null;
    _awaitingPicture = false;
    _faultSince = null;
    _torchTimer?.cancel();
    _torchTimer = null;
    _setTorchOn(false);
    cancelMicTest();
    final testing = _testing;
    await _enqueue(() async {
      await light.clear();
      await guardNativeVoid(native.stopAnalysis);
      await capture.close();
    });
    await testing;
    mic = BabyMic.checking;
    microphoneAllowed = true;
  }
}
