import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'baby_capture.dart';

class WebrtcBabyCapture implements BabyCapture {
  MediaStream? _audioStream;
  MediaStream? _videoStream;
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
      await _openVideo(fps);
    } catch (_) {
      await close();
      rethrow;
    }
    return _current!;
  }

  @override
  Future<CapturedMedia> swapVideo({required int fps}) async {
    final previous = _videoStream;
    final previousTrack =
        previous?.getVideoTracks().isEmpty ?? true
            ? null
            : previous!.getVideoTracks().first;
    try {
      await _openVideo(fps);
    } catch (_) {
      try {
        await _openVideo(_fps);
      } catch (_) {
        rethrow;
      }
    }
    if (previousTrack != null) {
      await previousTrack.stop();
    }
    await previous?.dispose();
    _fps = fps;
    return _current!;
  }

  Future<void> _openVideo(int fps) async {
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
    _current = CapturedMedia(
      stream: send ?? video,
      videoTrackId: videoTrack?.id,
      audioTrackId: _audioTrack(_audioStream)?.id,
      videoTrack: videoTrack,
      audioTrack: _audioTrack(_audioStream),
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
    final audio = _audioStream;
    final send = _sendStream;
    _videoStream = null;
    _audioStream = null;
    _sendStream = null;
    _current = null;
    for (final stream in [video, audio]) {
      if (stream == null) continue;
      for (final track in stream.getTracks()) {
        await track.stop();
      }
      await stream.dispose();
    }
    await send?.dispose();
  }
}
