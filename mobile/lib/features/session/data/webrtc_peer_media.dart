import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../core/time/clock.dart';
import '../domain/peer_media.dart';
import '../domain/sdp_hosts.dart';

class WebrtcPeerMedia implements PeerMedia {
  WebrtcPeerMedia({this.localStream, Clock? clock})
      : clock = clock ?? const SystemClock();

  final MediaStream? localStream;
  final Clock clock;
  RTCPeerConnection? _pc;
  RTCDataChannel? channel;
  final _ice = StreamController<PeerIce>.broadcast();
  final _channelMessages = StreamController<String>.broadcast();
  final _channelOpenChanges = StreamController<bool>.broadcast();
  final _remoteStreamChanges = StreamController<Object?>.broadcast();
  bool _gatheringDone = false;
  Completer<void>? _gatherWait;
  Timer? _gatherTimer;
  MediaStream? _remoteStream;

  RTCPeerConnection? get connection => _pc;

  @override
  Object? get remoteStream => _remoteStream;

  @override
  Stream<Object?> get remoteStreamChanges => _remoteStreamChanges.stream;

  @override
  Stream<PeerIce> get ice => _ice.stream;

  @override
  bool get channelOpen =>
      channel?.state == RTCDataChannelState.RTCDataChannelOpen;

  @override
  Stream<String> get channelMessages => _channelMessages.stream;

  @override
  Stream<bool> get channelOpenChanges => _channelOpenChanges.stream;

  @override
  Future<void> openBaby() async {
    await _open();
    final stream = localStream;
    if (stream != null) {
      for (final track in stream.getTracks()) {
        await _pc!.addTrack(track, stream);
      }
    }
    channel = await _pc!.createDataChannel(
      'ctl',
      RTCDataChannelInit()..ordered = true,
    );
    _bindChannel(channel!);
  }

  @override
  Future<void> openParent() async {
    await _playbackAudio();
    await _open();
  }

  Future<void> _playbackAudio() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return;
    await Helper.setAppleAudioConfiguration(
      AppleAudioConfiguration(
        appleAudioCategory: AppleAudioCategory.playback,
        appleAudioMode: AppleAudioMode.default_,
      ),
    );
  }

  @override
  Future<String?> makeOffer({required bool restart}) async {
    final pc = _pc;
    if (pc == null) return null;
    _gatheringDone = false;
    final offer = await pc.createOffer({
      'iceRestart': restart,
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': true,
    });
    await pc.setLocalDescription(offer);
    return _gatheredSdp();
  }

  @override
  Future<void> acceptOffer(String sdp) async {
    await _pc?.setRemoteDescription(
      RTCSessionDescription(keepHostCandidates(sdp), 'offer'),
    );
  }

  @override
  Future<String?> makeAnswer() async {
    final pc = _pc;
    if (pc == null) return null;
    _gatheringDone = false;
    final answer = await pc.createAnswer();
    await pc.setLocalDescription(answer);
    return _gatheredSdp();
  }

  @override
  Future<void> acceptAnswer(String sdp) async {
    await _pc?.setRemoteDescription(
      RTCSessionDescription(keepHostCandidates(sdp), 'answer'),
    );
  }

  Future<String?> _gatheredSdp() async {
    if (!_gatheringDone) {
      final wait = Completer<void>();
      _gatherWait = wait;
      _gatherTimer?.cancel();
      _gatherTimer = clock.once(peerGatherTimeout, () {
        if (!wait.isCompleted) wait.complete();
      });
      if (_gatheringDone && !wait.isCompleted) wait.complete();
      await wait.future;
      _gatherTimer?.cancel();
      _gatherTimer = null;
      if (identical(_gatherWait, wait)) _gatherWait = null;
    }
    return (await _pc?.getLocalDescription())?.sdp;
  }

  @override
  Future<void> applySenderLimits() async {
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

  @override
  Future<void> sendChannel(String text) async {
    final open = channel;
    if (open == null || open.state != RTCDataChannelState.RTCDataChannelOpen) {
      return;
    }
    await open.send(RTCDataChannelMessage(text));
  }

  @override
  Future<void> setRemoteAudioEnabled(bool enabled) async {
    final stream = _remoteStream;
    if (stream == null) return;
    for (final track in stream.getAudioTracks()) {
      track.enabled = true;
      await Helper.setVolume(enabled ? 1 : 0, track);
    }
  }

  @override
  Future<void> close() async {
    await channel?.close();
    channel = null;
    await _pc?.close();
    _pc = null;
    await _ice.close();
    await _channelMessages.close();
    await _channelOpenChanges.close();
    await _remoteStreamChanges.close();
    _gatherTimer?.cancel();
    final wait = _gatherWait;
    if (wait != null && !wait.isCompleted) wait.complete();
    _remoteStream = null;
  }

  void _bindChannel(RTCDataChannel open) {
    open.onMessage = (message) {
      if (message.isBinary) return;
      if (!_channelMessages.isClosed) _channelMessages.add(message.text);
    };
    open.onDataChannelState = (state) {
      if (!_channelOpenChanges.isClosed) {
        _channelOpenChanges.add(
          state == RTCDataChannelState.RTCDataChannelOpen,
        );
      }
    };
    if (open.state == RTCDataChannelState.RTCDataChannelOpen &&
        !_channelOpenChanges.isClosed) {
      _channelOpenChanges.add(true);
    }
  }

  Future<void> _open() async {
    _pc = await createPeerConnection({
      'iceServers': <Map<String, Object>>[],
      'sdpSemantics': 'unified-plan',
    });
    _pc!.onIceGatheringState = (state) {
      if (state == RTCIceGatheringState.RTCIceGatheringStateComplete) {
        _gatheringDone = true;
        final wait = _gatherWait;
        if (wait != null && !wait.isCompleted) wait.complete();
      }
    };
    _pc!.onIceConnectionState = (state) {
      if (_ice.isClosed) return;
      _ice.add(switch (state) {
        RTCIceConnectionState.RTCIceConnectionStateConnected =>
          PeerIce.connected,
        RTCIceConnectionState.RTCIceConnectionStateCompleted =>
          PeerIce.completed,
        RTCIceConnectionState.RTCIceConnectionStateDisconnected =>
          PeerIce.disconnected,
        RTCIceConnectionState.RTCIceConnectionStateFailed => PeerIce.failed,
        _ => PeerIce.other,
      });
    };
    _pc!.onDataChannel = (incoming) {
      channel = incoming;
      _bindChannel(incoming);
    };
    _pc!.onTrack = (event) {
      if (event.streams.isEmpty) return;
      final first = _remoteStream == null;
      _remoteStream = event.streams.first;
      if (first && localStream == null) {
        unawaited(_playbackAudio());
      }
      if (!_remoteStreamChanges.isClosed) {
        _remoteStreamChanges.add(_remoteStream);
      }
    };
  }
}
