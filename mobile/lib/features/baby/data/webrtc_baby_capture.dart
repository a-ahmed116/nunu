import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import 'baby_capture.dart';

const Duration babyAudioDefer = Duration(milliseconds: 500);

class WebrtcBabyCapture implements BabyCapture {
  WebrtcBabyCapture(
    this.native, {
    this.clock = const SystemClock(),
    this.audioDefer = babyAudioDefer,
  });

  final NunuNative native;
  final Clock clock;
  final Duration audioDefer;
  MediaStream? _audioStream;
  MediaStream? _videoStream;
  MediaStream? _sendStream;
  CapturedMedia? _current;
  RTCPeerConnection? _engine;
  Completer<void>? _pictureWait;
  Timer? _pictureTimer;
  var _pictureSeen = false;
  var _audioWoken = false;
  var _openGeneration = 0;

  @override
  CapturedMedia? get current => _current;

  @override
  Object? get preview => _videoStream;

  @override
  void notePicture() {
    _pictureSeen = true;
    _finishPictureWait();
  }

  @override
  void wakeAudio() {
    _audioWoken = true;
    _finishPictureWait();
  }

  void _finishPictureWait() {
    _pictureTimer?.cancel();
    _pictureTimer = null;
    final wait = _pictureWait;
    _pictureWait = null;
    if (wait != null && !wait.isCompleted) wait.complete();
  }

  Future<void> _waitForPicture() async {
    if (_pictureSeen || _audioWoken || audioDefer <= Duration.zero) return;
    final wait = Completer<void>();
    _pictureWait = wait;
    _pictureTimer = clock.once(audioDefer, _finishPictureWait);
    await wait.future;
  }

  @override
  Future<CapturedMedia> open({
    required bool microphone,
    void Function()? onCamera,
    bool Function()? stillWanted,
  }) async {
    await close();
    final generation = ++_openGeneration;
    _pictureSeen = false;
    _audioWoken = false;
    try {
      final video = await navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'facingMode': 'environment',
          'width': 1280,
          'height': 720,
          'frameRate': 24,
        },
      });
      _videoStream = video;
      if (generation != _openGeneration) {
        await close();
        throw StateError('closed');
      }
      if (stillWanted?.call() == false) {
        await close();
        return const CapturedMedia();
      }
      onCamera?.call();
      if (microphone && onCamera != null) {
        await _waitForPicture();
        if (generation != _openGeneration) {
          await close();
          throw StateError('closed');
        }
        if (stillWanted?.call() == false) {
          await close();
          return const CapturedMedia();
        }
      }
      final send = await createLocalMediaStream('nunu-baby');
      _sendStream = send;
      final videoTrack = video.getVideoTracks().isEmpty
          ? null
          : video.getVideoTracks().first;
      if (videoTrack != null) await send.addTrack(videoTrack);
      final audioTrack = microphone ? await _openAudio(send) : null;
      if (generation != _openGeneration) {
        await close();
        throw StateError('closed');
      }
      if (stillWanted?.call() == false) {
        await close();
        return const CapturedMedia();
      }
      _current = CapturedMedia(
        stream: send,
        videoTrackId: videoTrack?.id,
        audioTrackId: audioTrack?.id,
        videoTrack: videoTrack,
        audioTrack: audioTrack,
      );
    } catch (_) {
      await close();
      rethrow;
    }
    return _current!;
  }

  Future<MediaStreamTrack?> _openAudio(MediaStream send) async {
    try {
      final audio = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': false,
          'noiseSuppression': false,
          'autoGainControl': true,
        },
        'video': false,
      });
      _audioStream = audio;
      if (audio.getAudioTracks().isEmpty) return null;
      final track = audio.getAudioTracks().first;
      await send.addTrack(track);
      return track;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> listen() async {
    _engine = await createPeerConnection({
      'iceServers': <Map<String, Object>>[],
      'sdpSemantics': 'unified-plan',
    });
    await NativeAudioManagement.startLocalRecording();
  }

  @override
  Future<void> stopListening({required bool keepRecording}) async {
    final engine = _engine;
    if (engine == null) return;
    _engine = null;
    if (!keepRecording) {
      try {
        await NativeAudioManagement.stopLocalRecording();
      } catch (_) {}
    }
    try {
      await engine.close();
    } catch (_) {}
    try {
      await engine.dispose();
    } catch (_) {}
  }

  @override
  Future<bool> hasTorch() async {
    final track = _current?.videoTrack;
    if (track is! MediaStreamTrack) return false;
    try {
      return await track.hasTorch();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> setTorch(bool on, {double level = 1}) async {
    try {
      return await native.setTorchLevel(on ? level : 0);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> setVideoEnabled(bool enabled) async {
    final track = _current?.videoTrack;
    if (track is MediaStreamTrack) track.enabled = enabled;
  }

  @override
  Future<void> close() async {
    _openGeneration += 1;
    _finishPictureWait();
    final video = _videoStream;
    final audio = _audioStream;
    final send = _sendStream;
    _videoStream = null;
    _audioStream = null;
    _sendStream = null;
    _current = null;
    await _releaseStreams([send, video, audio]);
  }

  Future<void> _releaseStreams(List<MediaStream?> streams) async {
    final tracks = <MediaStreamTrack>[];
    for (final stream in streams) {
      if (stream == null) continue;
      for (final track in List<MediaStreamTrack>.from(stream.getTracks())) {
        try {
          await stream.removeTrack(track);
        } catch (_) {}
        if (!tracks.contains(track)) tracks.add(track);
      }
    }
    for (final stream in streams) {
      if (stream == null) continue;
      try {
        await stream.dispose();
      } catch (_) {}
    }
    for (final track in tracks) {
      try {
        await track.stop();
      } catch (_) {}
    }
  }
}
