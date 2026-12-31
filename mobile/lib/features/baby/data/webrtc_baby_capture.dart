import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nunu_native/nunu_native.dart';

import 'baby_capture.dart';

class WebrtcBabyCapture implements BabyCapture {
  WebrtcBabyCapture(this.native);

  final NunuNative native;
  MediaStream? _audioStream;
  MediaStream? _videoStream;
  MediaStream? _sendStream;
  RTCPeerConnection? _hold;
  RTCPeerConnection? _holdRemote;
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
      await _startSending(_sendStream!);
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

  Future<void> _startSending(MediaStream stream) async {
    final hold = await createPeerConnection({
      'iceServers': <Object>[],
      'sdpSemantics': 'unified-plan',
    });
    final remote = await createPeerConnection({
      'iceServers': <Object>[],
      'sdpSemantics': 'unified-plan',
    });
    _hold = hold;
    _holdRemote = remote;
    hold.onIceCandidate = (candidate) {
      if (candidate.candidate != null) remote.addCandidate(candidate);
    };
    remote.onIceCandidate = (candidate) {
      if (candidate.candidate != null) hold.addCandidate(candidate);
    };
    remote.onTrack = (event) {
      final track = event.track;
      if (track.kind != 'audio') return;
      track.enabled = false;
      unawaited(Helper.setVolume(0, track));
    };
    for (final track in stream.getTracks()) {
      await hold.addTrack(track, stream);
    }
    final offer = await hold.createOffer();
    await hold.setLocalDescription(offer);
    await remote.setRemoteDescription(offer);
    final answer = await remote.createAnswer();
    await remote.setLocalDescription(answer);
    await hold.setRemoteDescription(answer);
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
    final hold = _hold;
    final remote = _holdRemote;
    _videoStream = null;
    _audioStream = null;
    _sendStream = null;
    _hold = null;
    _holdRemote = null;
    _current = null;
    try {
      await hold?.close();
    } catch (_) {}
    try {
      await remote?.close();
    } catch (_) {}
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
