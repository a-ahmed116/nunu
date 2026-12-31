import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nunu_native/nunu_native.dart';

import 'baby_capture.dart';

class WebrtcBabyCapture implements BabyCapture {
  WebrtcBabyCapture(this.native);

  final NunuNative native;
  MediaStream? _audioStream;
  MediaStream? _videoStream;
  MediaStream? _sendStream;
  CapturedMedia? _current;
  RTCPeerConnection? _engine;

  @override
  CapturedMedia? get current => _current;

  @override
  Future<CapturedMedia> open({required bool microphone}) async {
    await close();
    try {
      _sendStream = await createLocalMediaStream('nunu-baby');
      final audioFuture = microphone
          ? _openAudio(_sendStream!)
          : Future<MediaStreamTrack?>.value(null);
      final videoFuture = navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'facingMode': 'environment',
          'width': 1280,
          'height': 720,
          'frameRate': 24,
        },
      });
      MediaStream? video;
      Object? videoError;
      StackTrace? videoStack;
      try {
        video = await videoFuture;
      } catch (error, stack) {
        videoError = error;
        videoStack = stack;
      }
      final audioTrack = await audioFuture;
      if (videoError != null) {
        Error.throwWithStackTrace(videoError, videoStack!);
      }
      final openedVideo = video!;
      final videoTrack = openedVideo.getVideoTracks().isEmpty
          ? null
          : openedVideo.getVideoTracks().first;
      if (videoTrack != null) await _sendStream!.addTrack(videoTrack);
      _videoStream = openedVideo;
      _current = CapturedMedia(
        stream: _sendStream,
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
