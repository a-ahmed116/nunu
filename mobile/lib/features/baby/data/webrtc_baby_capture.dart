import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../core/diagnostics/diagnostics_log.dart';
import 'baby_capture.dart';
import 'mic_hold.dart';

class WebrtcBabyCapture implements BabyCapture {
  WebrtcBabyCapture(this.native);

  final NunuNative native;
  MediaStream? _audioStream;
  MediaStream? _videoStream;
  MediaStream? _sendStream;
  final MicHold _hold = MicHold();
  CapturedMedia? _current;

  @override
  CapturedMedia? get current => _current;

  @override
  Future<CapturedMedia> open() async {
    await close();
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
      final video = await navigator.mediaDevices.getUserMedia({
        'audio': false,
        'video': {
          'facingMode': 'environment',
          'width': 1280,
          'height': 720,
          'frameRate': 24,
        },
      });
      final videoTrack = video.getVideoTracks().isEmpty
          ? null
          : video.getVideoTracks().first;
      if (videoTrack != null) await _sendStream!.addTrack(videoTrack);
      _videoStream = video;
      if (audioTrack != null) {
        try {
          await _hold.start(audioTrack, _sendStream!);
        } catch (error) {
          await _hold.stop();
          DiagnosticsLog.add('mic hold failed $error');
        }
      }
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
    await _hold.stop();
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
