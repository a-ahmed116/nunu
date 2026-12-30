import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/diagnostics/diagnostics_log.dart';
import '../session/data/lan_discovery.dart';
import '../session/data/session_client.dart';
import '../session/data/session_server.dart';
import '../session/domain/link_state.dart';
import '../session/domain/nearby_phone.dart';
import '../session/domain/session_message.dart';
import 'spike_peer.dart';

enum SpikeRole { none, baby, parent }

class SpikeSession extends ChangeNotifier {
  SpikeSession(this._native);

  final NunuNative _native;
  final LanDiscovery discovery = LanDiscovery();
  SpikePeer peer = SpikePeer();
  SessionServer? _server;
  SessionClient? _client;
  StreamSubscription<List<NearbyPhone>>? _phonesSub;
  StreamSubscription<SessionInbound>? _serverSub;
  StreamSubscription<SessionMessage>? _clientSub;
  StreamSubscription<NativeEvent>? _nativeSub;
  Timer? _rimTimer;
  Timer? _connectTimer;

  SpikeRole role = SpikeRole.none;
  List<NearbyPhone> phones = const [];
  String linkLabel = 'idle';
  String candidateLabel = '';
  bool muted = false;
  bool cycleRim = false;
  bool inWindow = false;
  PipRim rim = PipRim.quiet;
  String? errorKey;
  bool connecting = false;
  String babyTitle = 'The baby phone is on';
  String parentTitle = 'Nunu is monitoring';

  String _parentId = '';
  String? _session;
  Completer<void>? _videoSizeWait;

  int get serverPort => _server?.port ?? 0;
  String? get sessionId => _session;
  String get parentId => _parentId;
  SessionClient? get sessionClient => _client;

  Future<void> startBaby() async {
    await stop();
    peer = SpikePeer();
    role = SpikeRole.baby;
    errorKey = null;
    notifyListeners();
    final camera = await Permission.camera.request();
    final mic = await Permission.microphone.request();
    if (!camera.isGranted || !mic.isGranted) {
      errorKey = 'camera';
      notifyListeners();
      return;
    }
    await peer.initRenderer();
    await peer.openCamera();
    final name = await discovery.deviceName();
    final server = SessionServer(deviceName: name);
    _server = server;
    await server.start();
    _serverSub = server.messages.listen(_onBabyMessage);
    final id = discovery.newId();
    await discovery.broadcast(
      id: id,
      name: name,
      port: server.port,
      busy: false,
    );
    await _native.startService(role: MonitorRole.baby, title: babyTitle);
    await _native.setKeepScreenOn(true);
    DiagnosticsLog.add('baby started');
    linkLabel = 'waiting';
    notifyListeners();
  }

  Future<void> startParent() async {
    await stop();
    peer = SpikePeer();
    role = SpikeRole.parent;
    errorKey = null;
    _parentId = discovery.newId();
    notifyListeners();
    await peer.initRenderer();
    _phonesSub = discovery.phones.listen((value) {
      phones = value;
      notifyListeners();
    });
    await discovery.startDiscovery();
    _nativeSub = _native.events.listen(_onNative);
    await _configureParentAudio();
    linkLabel = 'searching';
    DiagnosticsLog.add('parent started');
    notifyListeners();
  }

  Future<void> connectTo(NearbyPhone phone) async {
    if (phone.busy || connecting) return;
    connecting = true;
    notifyListeners();
    try {
      await _openParentLink(phone);
    } catch (_) {
      errorKey = 'unreachable';
      connecting = false;
      notifyListeners();
    }
  }

  Future<void> toggleMute() async {
    muted = !muted;
    await peer.setMuted(muted);
    notifyListeners();
  }

  void setCycleRim(bool enabled) {
    cycleRim = enabled;
    _rimTimer?.cancel();
    _rimTimer = null;
    if (!enabled) {
      rim = PipRim.quiet;
      _native.setPipRim(rim);
      notifyListeners();
      return;
    }
    _rimTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      rim = switch (rim) {
        PipRim.quiet => PipRim.crying,
        PipRim.crying => PipRim.lost,
        PipRim.lost => PipRim.none,
        PipRim.none => PipRim.quiet,
      };
      _native.setPipRim(rim);
      notifyListeners();
    });
  }

  Future<void> stop() async {
    _rimTimer?.cancel();
    _connectTimer?.cancel();
    _rimTimer = null;
    _connectTimer = null;
    final videoWait = _videoSizeWait;
    _videoSizeWait = null;
    if (videoWait != null && !videoWait.isCompleted) videoWait.complete();
    await _phonesSub?.cancel();
    await _serverSub?.cancel();
    await _clientSub?.cancel();
    await _nativeSub?.cancel();
    _phonesSub = null;
    _serverSub = null;
    _clientSub = null;
    _nativeSub = null;
    await discovery.stopBroadcast();
    await discovery.stopDiscovery();
    await _client?.close();
    _client = null;
    await _server?.stop();
    _server = null;
    try {
      await peer.close();
    } catch (_) {}
    await _native.detachPip();
    await _native.stopService();
    await _native.setKeepScreenOn(false);
    await _native.setScreenBrightness(null);
    role = SpikeRole.none;
    phones = const [];
    connecting = false;
    inWindow = false;
    muted = false;
    cycleRim = false;
    linkLabel = 'idle';
    candidateLabel = '';
    _session = null;
    notifyListeners();
  }

  Future<void> _openParentLink(NearbyPhone phone) async {
    if (phone.addresses.isEmpty) {
      throw StateError('no address');
    }
    await _configureParentAudio();
    SessionClient? connected;
    for (final host in phone.addresses) {
      final attempt = SessionClient();
      var abandoned = false;
      final pending = attempt.connect(host: host, port: phone.port);
      try {
        await pending.timeout(const Duration(seconds: 3));
        connected = attempt;
        break;
      } catch (_) {
        abandoned = true;
        pending.then((_) {
          if (abandoned) attempt.close();
        }, onError: (_) {});
        await attempt.close();
      }
    }
    if (connected == null) {
      throw StateError('unreachable');
    }
    _client = connected;
    _clientSub = connected.messages.listen(_onParentMessage);
    connected.send(
      SessionMessage.hello(v: 1, parentId: _parentId, session: _session),
    );
    linkLabel = 'connecting';
    connecting = false;
    notifyListeners();
    _connectTimer?.cancel();
    _connectTimer = Timer(const Duration(seconds: 15), () {
      if (peer.linkState != LinkState.live) {
        errorKey = 'unreachable';
        linkLabel = 'lost';
        notifyListeners();
      }
    });
  }

  Future<void> _onBabyMessage(SessionInbound inbound) async {
    final message = inbound.message;
    if (message is HelloMessage) {
      DiagnosticsLog.add('parent hello');
      await peer.createBaby(
        sendOffer: (sdp, restart) {
          _server?.send(
            inbound.client,
            SessionMessage.offer(sdp: sdp, restart: restart),
          );
        },
      );
      peer.onLink = (state) {
        linkLabel = state.name;
        notifyListeners();
      };
      candidateLabel = peer.candidateTypes.join(', ');
      notifyListeners();
      return;
    }
    if (message is AnswerMessage) {
      await peer.acceptAnswer(message.sdp);
      candidateLabel = peer.candidateTypes.join(', ');
      notifyListeners();
    }
  }

  Future<void> _onParentMessage(SessionMessage message) async {
    if (message is WelcomeMessage) {
      _session = message.session;
      await peer.createParent();
      peer.onLive = () async {
        _connectTimer?.cancel();
        await _attachPip();
        linkLabel = 'live';
        connecting = false;
        notifyListeners();
        await _resizePip();
        await _native.startService(role: MonitorRole.parent, title: parentTitle);
        await _native.setKeepScreenOn(true);
        await _configureParentAudio();
      };
      peer.onLink = (state) {
        linkLabel = state.name;
        notifyListeners();
      };
      DiagnosticsLog.add('welcome');
      notifyListeners();
      return;
    }
    if (message is OfferMessage) {
      await peer.acceptOffer(
        message.sdp,
        sendAnswer: (sdp, _) {
          _client?.send(SessionMessage.answer(sdp: sdp));
        },
      );
      candidateLabel = peer.candidateTypes.join(', ');
      notifyListeners();
      return;
    }
    if (message is DeclinedMessage) {
      errorKey = 'unreachable';
      linkLabel = message.reason;
      notifyListeners();
    }
  }

  Future<void> _attachPip() async {
    if (role != SpikeRole.parent) return;
    final trackId = peer.remoteVideoTrackId;
    if (trackId == null) return;
    await _native.attachPip(
      remoteTrackId: trackId,
      autoEnter: true,
      width: 16,
      height: 9,
    );
    await _native.setPipRim(rim);
  }

  Future<void> _resizePip() async {
    if (role != SpikeRole.parent) return;
    final trackId = peer.remoteVideoTrackId;
    if (trackId == null) return;
    await _waitForVideoSize();
    if (role != SpikeRole.parent) return;
    final width = peer.renderer.videoWidth;
    final height = peer.renderer.videoHeight;
    if (width <= 0 || height <= 0) return;
    await _native.attachPip(
      remoteTrackId: trackId,
      autoEnter: true,
      width: width,
      height: height,
    );
    await _native.setPipRim(rim);
  }

  Future<void> _waitForVideoSize() async {
    if (peer.renderer.videoWidth > 0 && peer.renderer.videoHeight > 0) return;
    final ready = Completer<void>();
    _videoSizeWait = ready;
    void check() {
      if (peer.renderer.videoWidth > 0 &&
          peer.renderer.videoHeight > 0 &&
          !ready.isCompleted) {
        ready.complete();
      }
    }

    peer.renderer.addListener(check);
    final previous = peer.renderer.onResize;
    peer.renderer.onResize = () {
      previous?.call();
      check();
    };
    check();
    try {
      await ready.future;
    } finally {
      if (identical(_videoSizeWait, ready)) _videoSizeWait = null;
      try {
        peer.renderer.removeListener(check);
      } catch (_) {}
      peer.renderer.onResize = previous;
    }
  }

  void _onNative(NativeEvent event) {
    if (event is PipChanged) {
      inWindow = event.active;
      notifyListeners();
    }
    if (event is PipFailed) {
      DiagnosticsLog.add('pip failed');
    }
  }

  Future<void> _configureParentAudio() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    await Helper.setAppleAudioConfiguration(
      AppleAudioConfiguration(
        appleAudioCategory: AppleAudioCategory.playback,
        appleAudioMode: AppleAudioMode.default_,
      ),
    );
    DiagnosticsLog.add('audio playback');
  }
}
