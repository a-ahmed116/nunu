import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'baby_capture.dart';

class WebrtcBabyCapture implements BabyCapture {
  MediaStream? _audioStream;
  MediaStream? _videoStream;
  MediaStream? _replacedVideo;
  MediaStreamTrack? _replacedTrack;
  MediaStream? _sendStream;
  CapturedMedia? _current;
  var _fps = 24;

  @override
  CapturedMedia? get current => _current;

  @override
  Future<CapturedMedia> open({int fps = 24}) async {
    await close();
    _fps = fps;
    final audio = await navigator.mediaDevices.getUserMedia({
      'audio': {
        'echoCancellation': false,
        'noiseSuppression': false,
        'autoGainControl': true,
      },
      'video': false,
    });
    _audioStream = audio;
    try {
      _sendStream = await createLocalMediaStream('nunu-baby');
      final audioTrack = _audioTrack(audio);
      if (audioTrack != null) await _sendStream!.addTrack(audioTrack);
      await _openVideo(fps, fallback: false);
    } catch (_) {
      await close();
      rethrow;
    }
    return _current!;
  }

  @override
  Future<CapturedMedia> swapVideo({required int fps}) async {
    _replacedVideo = _videoStream;
    _replacedTrack =
        _videoStream?.getVideoTracks().isEmpty ?? true
            ? null
            : _videoStream!.getVideoTracks().first;
    try {
      await _openVideo(fps, fallback: false);
    } catch (_) {
      try {
        await _openVideo(_fps, fallback: true);
      } catch (_) {
        rethrow;
      }
    }
    return _current!;
  }

  @override
  Future<void> stopReplacedVideo() async {
    final track = _replacedTrack;
    final stream = _replacedVideo;
    _replacedTrack = null;
    _replacedVideo = null;
    if (track != null) await track.stop();
    await stream?.dispose();
  }

  Future<void> _openVideo(int fps, {required bool fallback}) async {
    final video = await navigator.mediaDevices.getUserMedia({
      'audio': false,
      'video': {
        'facingMode': 'environment',
        'width': 1280,
        'height': 720,
        'frameRate': fps,
      },
    });
    final videoTrack =
        video.getVideoTracks().isEmpty ? null : video.getVideoTracks().first;
    final send = _sendStream;
    if (send != null) {
      final old = send.getVideoTracks();
      for (final track in old) {
        await send.removeTrack(track, removeFromNative: false);
      }
      if (videoTrack != null) await send.addTrack(videoTrack);
    }
    _videoStream = video;
    if (!fallback) _fps = fps;
    _current = CapturedMedia(
      stream: send ?? video,
      videoTrackId: videoTrack?.id,
      audioTrackId: _audioTrack(_audioStream)?.id,
      videoTrack: videoTrack,
      audioTrack: _audioTrack(_audioStream),
      fps: fallback ? _fps : fps,
      usedFallback: fallback,
    );
  }

  MediaStreamTrack? _audioTrack(MediaStream? audio) {
    if (audio == null || audio.getAudioTracks().isEmpty) return null;
    return audio.getAudioTracks().first;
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
  Future<bool> setTorch(bool on) async {
    final track = _current?.videoTrack;
    if (track is! MediaStreamTrack) return false;
    try {
      await track.setTorch(on);
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> close() async {
    final video = _videoStream;
    final replaced = _replacedVideo;
    final audio = _audioStream;
    final send = _sendStream;
    _videoStream = null;
    _replacedVideo = null;
    _replacedTrack = null;
    _audioStream = null;
    _sendStream = null;
    _current = null;
    for (final stream in [video, replaced, audio, send]) {
      if (stream == null) continue;
      for (final track in List<MediaStreamTrack>.from(stream.getTracks())) {
        await stream.removeTrack(track);
        await track.stop();
      }
      await stream.dispose();
    }
  }
}
