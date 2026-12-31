import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

class MicHold {
  RTCPeerConnection? _hold;
  RTCPeerConnection? _remote;
  final _toHold = <RTCIceCandidate>[];
  final _toRemote = <RTCIceCandidate>[];
  var _ready = false;

  Future<void> start(MediaStreamTrack audio, MediaStream stream) async {
    await stop();
    final hold = await createPeerConnection({
      'iceServers': <Object>[],
      'sdpSemantics': 'unified-plan',
    });
    final remote = await createPeerConnection({
      'iceServers': <Object>[],
      'sdpSemantics': 'unified-plan',
    });
    _hold = hold;
    _remote = remote;
    hold.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      _take(remote, _toRemote, candidate);
    };
    remote.onIceCandidate = (candidate) {
      if (candidate.candidate == null) return;
      _take(hold, _toHold, candidate);
    };
    remote.onTrack = (event) {
      final track = event.track;
      if (track.kind != 'audio') return;
      track.enabled = false;
      unawaited(Helper.setVolume(0, track));
    };
    await hold.addTrack(audio, stream);
    final offer = await hold.createOffer();
    await hold.setLocalDescription(offer);
    await remote.setRemoteDescription(offer);
    final answer = await remote.createAnswer();
    await remote.setLocalDescription(answer);
    await hold.setRemoteDescription(answer);
    _ready = true;
    await _flush(hold, _toHold);
    await _flush(remote, _toRemote);
  }

  Future<void> stop() async {
    _ready = false;
    _toHold.clear();
    _toRemote.clear();
    final hold = _hold;
    final remote = _remote;
    _hold = null;
    _remote = null;
    try {
      await hold?.close();
    } catch (_) {}
    try {
      await remote?.close();
    } catch (_) {}
  }

  void _take(
    RTCPeerConnection peer,
    List<RTCIceCandidate> pending,
    RTCIceCandidate candidate,
  ) {
    if (!_ready) {
      pending.add(candidate);
      return;
    }
    unawaited(_add(peer, candidate));
  }

  Future<void> _flush(
    RTCPeerConnection peer,
    List<RTCIceCandidate> pending,
  ) async {
    final queued = List<RTCIceCandidate>.from(pending);
    pending.clear();
    for (final candidate in queued) {
      await _add(peer, candidate);
    }
  }

  Future<void> _add(RTCPeerConnection peer, RTCIceCandidate candidate) async {
    try {
      await peer.addCandidate(candidate);
    } catch (_) {}
  }
}
