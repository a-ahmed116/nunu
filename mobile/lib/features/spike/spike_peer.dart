import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../session/domain/link_state.dart';
import '../session/domain/sdp_hosts.dart';

typedef SdpReady = void Function(String sdp, bool restart);

class SpikePeer {
  RTCPeerConnection? _pc;
  MediaStream? localStream;
  MediaStream? remoteStream;
  RTCDataChannel? channel;
  RTCVideoRenderer renderer = RTCVideoRenderer();
  LinkState linkState = LinkState.connecting;
  final Set<String> candidateTypes = {};
  Timer? _gatherTimer;
  Completer<void>? _gather;
  bool _closed = false;
  bool _rendererReady = false;
  bool _waitForRemoteVideo = false;
  bool _iceConnected = false;
  bool _liveSent = false;

  Future<void> Function()? onLive;
  void Function(LinkState state)? onLink;
  void Function(RTCDataChannel channel)? onChannel;

  Future<void> initRenderer() async {
    await renderer.initialize();
    _rendererReady = true;
  }

  Future<void> openCamera() async {
    localStream = await navigator.mediaDevices.getUserMedia({
      'audio': {
        'echoCancellation': false,
        'noiseSuppression': false,
        'autoGainControl': true,
      },
      'video': {
        'facingMode': 'environment',
        'width': 1280,
        'height': 720,
        'frameRate': 24,
      },
    });
    renderer.srcObject = localStream;
  }

  Future<void> createBaby({required SdpReady sendOffer}) async {
    _waitForRemoteVideo = false;
    await _createPc();
    final stream = localStream;
    if (stream == null) return;
    for (final track in stream.getTracks()) {
      await _pc!.addTrack(track, stream);
    }
    channel = await _pc!.createDataChannel(
      'ctl',
      RTCDataChannelInit()..ordered = true,
    );
    onChannel?.call(channel!);
    await _offer(sendOffer, restart: false);
  }

  Future<void> createParent() async {
    _waitForRemoteVideo = true;
    await _createPc();
  }

  Future<void> acceptOffer(String sdp, {required SdpReady sendAnswer}) async {
    final pc = _pc;
    if (pc == null || _closed) return;
    candidateTypes.addAll(candidateTypesIn(sdp));
    await pc.setRemoteDescription(
      RTCSessionDescription(keepHostCandidates(sdp), 'offer'),
    );
    if (_closed) return;
    final answer = await pc.createAnswer();
    if (_closed) return;
    await pc.setLocalDescription(answer);
    if (_closed) return;
    final local = await _waitGathered();
    if (_closed) return;
    if (local != null) {
      candidateTypes.addAll(candidateTypesIn(local));
      sendAnswer(local, false);
    }
  }

  Future<void> acceptAnswer(String sdp) async {
    final pc = _pc;
    if (pc == null) return;
    candidateTypes.addAll(candidateTypesIn(sdp));
    await pc.setRemoteDescription(
      RTCSessionDescription(keepHostCandidates(sdp), 'answer'),
    );
    await _applySenderLimits();
  }

  Future<void> restartBaby({required SdpReady sendOffer}) async {
    await _offer(sendOffer, restart: true);
  }

  Future<void> setMuted(bool muted) async {
    final tracks = remoteStream?.getAudioTracks() ?? const [];
    for (final track in tracks) {
      await Helper.setVolume(muted ? 0 : 1, track);
    }
  }

  String? get remoteVideoTrackId {
    final tracks = remoteStream?.getVideoTracks();
    if (tracks == null || tracks.isEmpty) return null;
    return tracks.first.id;
  }

  RTCPeerConnection? get connection => _pc;

  Future<void> close() async {
    _closed = true;
    _gatherTimer?.cancel();
    _gatherTimer = null;
    await channel?.close();
    channel = null;
    await _pc?.close();
    _pc = null;
    final local = localStream;
    localStream = null;
    if (local != null) {
      for (final track in local.getTracks()) {
        await track.stop();
      }
      await local.dispose();
    }
    remoteStream = null;
    if (_rendererReady) {
      renderer.srcObject = null;
      await renderer.dispose();
      _rendererReady = false;
    }
  }

  Future<void> _createPc() async {
    _iceConnected = false;
    _liveSent = false;
    _pc = await createPeerConnection({
      'iceServers': <Map<String, Object>>[],
      'sdpSemantics': 'unified-plan',
    });
    _pc!.onIceGatheringState = (state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete) {
        final gather = _gather;
        if (gather != null && !gather.isCompleted) gather.complete();
      }
    };
    _pc!.onIceConnectionState = (state) {
      if (_closed) return;
      if (state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        _iceConnected = true;
        if (_waitForRemoteVideo) {
          _maybeGoLive();
        } else {
          _setLink(LinkState.live);
        }
      } else if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        _iceConnected = false;
        _setLink(LinkState.reconnecting);
      } else if (state ==
          RTCIceConnectionState.RTCIceConnectionStateDisconnected) {
        _iceConnected = false;
        Future<void>.delayed(const Duration(seconds: 2), () {
          if (_closed) return;
          if (_iceConnected) return;
          if (linkState == LinkState.live) {
            _setLink(LinkState.reconnecting);
          }
        });
      }
    };
    _pc!.onTrack = (event) {
      if (event.streams.isEmpty) return;
      remoteStream = event.streams.first;
      renderer.srcObject = remoteStream;
      _maybeGoLive();
    };
    _pc!.onAddStream = (stream) {
      remoteStream = stream;
      renderer.srcObject = stream;
      _maybeGoLive();
    };
    _pc!.onDataChannel = (incoming) {
      channel = incoming;
      onChannel?.call(incoming);
    };
  }

  Future<void> _offer(SdpReady sendOffer, {required bool restart}) async {
    final pc = _pc;
    if (pc == null) return;
    final offer = await pc.createOffer({
      'iceRestart': restart,
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    });
    await pc.setLocalDescription(offer);
    final local = await _waitGathered();
    if (local != null) {
      candidateTypes.addAll(candidateTypesIn(local));
      sendOffer(local, restart);
    }
  }

  Future<String?> _waitGathered() async {
    final pc = _pc;
    if (pc == null) return null;
    if (pc.iceGatheringState ==
        RTCIceGatheringState.RTCIceGatheringStateComplete) {
      return (await pc.getLocalDescription())?.sdp;
    }
    _gather = Completer<void>();
    _gatherTimer?.cancel();
    _gatherTimer = Timer(const Duration(seconds: 3), () {
      final gather = _gather;
      if (gather != null && !gather.isCompleted) gather.complete();
    });
    await _gather!.future;
    _gatherTimer?.cancel();
    return (await pc.getLocalDescription())?.sdp;
  }

  Future<void> _applySenderLimits() async {
    final pc = _pc;
    if (pc == null) return;
    final senders = await pc.getSenders();
    for (final sender in senders) {
      if (sender.track?.kind != 'video') continue;
      final params = sender.parameters;
      final encodings = params.encodings;
      if (encodings != null) {
        for (final encoding in encodings) {
          encoding.maxBitrate = 4000000;
        }
      }
      params.degradationPreference =
          RTCDegradationPreference.MAINTAIN_RESOLUTION;
      await sender.setParameters(params);
    }
  }

  void _setLink(LinkState state) {
    linkState = state;
    onLink?.call(state);
  }

  void _maybeGoLive() {
    if (!_waitForRemoteVideo || !_iceConnected) return;
    if (remoteVideoTrackId == null) return;
    _setLink(LinkState.live);
    if (_liveSent) return;
    _liveSent = true;
    onLive?.call();
  }
}
