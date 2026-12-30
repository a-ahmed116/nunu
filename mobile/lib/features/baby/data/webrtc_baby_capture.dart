import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'baby_capture.dart';

class WebrtcBabyCapture implements BabyCapture {
  MediaStream? _stream;
  CapturedMedia? _current;

  @override
  CapturedMedia? get current => _current;

  @override
  Future<CapturedMedia> open({int fps = 24}) async {
    await close();
    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': {
        'echoCancellation': false,
        'noiseSuppression': false,
        'autoGainControl': true,
      },
      'video': {
        'facingMode': 'environment',
        'width': 1280,
        'height': 720,
        'frameRate': fps,
      },
    });
    _stream = stream;
    final video = stream.getVideoTracks().isEmpty
        ? null
        : stream.getVideoTracks().first;
    final audio = stream.getAudioTracks().isEmpty
        ? null
        : stream.getAudioTracks().first;
    _current = CapturedMedia(
      stream: stream,
      videoTrackId: video?.id,
      audioTrackId: audio?.id,
      videoTrack: video,
    );
    return _current!;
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
    final stream = _stream;
    _stream = null;
    _current = null;
    if (stream == null) return;
    for (final track in stream.getTracks()) {
      await track.stop();
    }
    await stream.dispose();
  }
}
