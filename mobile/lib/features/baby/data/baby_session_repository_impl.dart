import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../../session/data/session_server.dart';
import '../../session/domain/command_limiter.dart';
import '../../session/domain/control_protocol.dart';
import '../../session/domain/discovery_repository.dart';
import '../../session/domain/event_kind.dart';
import '../../session/domain/peer_link.dart';
import '../../session/domain/peer_media.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
import '../../session/domain/sensitivity_level.dart';
import '../../session/domain/session_message.dart';
import '../../session/domain/torch_state.dart';
import '../domain/baby_session_repository.dart';
import '../domain/cry_judge.dart';
import '../domain/motion_judge.dart';
import '../domain/night_decider.dart';
import '../domain/scene_quiet.dart';
import '../domain/wake_judge.dart';
import 'baby_capture.dart';

const Duration torchLimit = Duration(seconds: 60);
const Duration dropHold = Duration(minutes: 10);
const Duration statusEvery = Duration(seconds: 2);
const Duration cryTickEvery = Duration(milliseconds: 500);

typedef SessionServerFactory = SessionServer Function(String deviceName);

class BabySessionRepositoryImpl implements BabySessionRepository {
  BabySessionRepositoryImpl({
    required this.clock,
    required this.native,
    required this.discovery,
    required this.capture,
    required this.mediaFactory,
    required this.cryPlatform,
    SessionServerFactory? serverFactory,
  })  : serverFactory = serverFactory ??
            ((name) => SessionServer(deviceName: name)),
        _scene = SceneQuiet(clock);

  final Clock clock;
  final NunuNative native;
  final DiscoveryRepository discovery;
  final BabyCapture capture;
  final PeerMediaFactory mediaFactory;
  final CryPlatform cryPlatform;
  final SessionServerFactory serverFactory;

  final _snapshots = StreamController<BabySessionSnapshot>.broadcast();
  BabySessionSnapshot _snapshot = BabySessionSnapshot.idle;
  final Map<String, _BabyParent> _parents = {};
  final SceneQuiet _scene;
  late NightDecider _night;
  late WakeJudge _wake;
  SessionServer? _server;
  StreamSubscription<SessionInbound>? _messages;
  StreamSubscription<SessionLeft>? _left;
  StreamSubscription<NativeEvent>? _nativeEvents;
  Timer? _statusTimer;
  Timer? _levelTimer;
  Timer? _cryTimer;
  Timer? _torchTimer;
  int _generation = 0;
  var _running = false;
  var _torchOn = false;
  var _torchAvailable = false;
  var _cameraOk = true;
  var _micOk = true;
  double? _battery;
  var _charging = false;
  var _level = 0.0;
  var _autoNight = true;
  var _eventId = 0;
  DateTime? _sessionStart;
  final _cryWas = <String, bool>{};
  final _moveWas = <String, bool>{};
  var _wakeWas = false;
  String _babyId = '';
  String _name = 'Nunu';
  String _qr = '';
  int _port = 0;
  var _nightTrack = false;

  @override
  Stream<BabySessionSnapshot> get snapshots => _snapshots.stream;

  @override
  BabySessionSnapshot get snapshot => _snapshot;

  @override
  Future<void> start() async {
    if (_running) return;
    final generation = ++_generation;
    _night = NightDecider(clock);
    _wake = WakeJudge(clock, scene: _scene);
    _running = true;
    _cameraOk = true;
    _micOk = true;
    _torchOn = false;
    _sessionStart = clock.now();
    _eventId = 0;
    await guardNativeVoid(() => native.setKeepScreenOn(true));
    await guardNativeVoid(
      () => native.startService(role: MonitorRole.baby, title: 'Nunu'),
    );
    await guardNativeVoid(() => native.watchBattery(true));
    _nativeEvents = native.events.listen(_onNative);
    _name = await discovery.deviceName();
    if (!_alive(generation)) return;
    final server = serverFactory(_name);
    _server = server;
    await server.start();
    if (!_alive(generation)) {
      await server.stop();
      return;
    }
    _port = server.port;
    _babyId = discovery.newId();
    _messages = server.messages.listen((inbound) {
      unawaited(_onSignal(inbound));
    });
    _left = server.left.listen((left) {
      unawaited(_onLeft(left));
    });
    await _refreshQr();
    await discovery.startBroadcast(
      id: _babyId,
      name: _name,
      port: _port,
      busy: false,
    );
    _statusTimer = clock.periodic(statusEvery, _broadcastStatus);
    _levelTimer = clock.periodic(const Duration(milliseconds: 200), _broadcastLevel);
    _cryTimer = clock.periodic(cryTickEvery, _tickCries);
    _emit();
  }

  @override
  Future<void> end() async {
    if (!_running && _server == null && _parents.isEmpty) return;
    _generation += 1;
    _running = false;
    for (final parent in List<_BabyParent>.from(_parents.values)) {
      await _sendControl(parent, const PeerMessage.end());
      final handle = parent.handle;
      final server = _server;
      if (handle != null && server != null) {
        await server.send(handle, const SessionMessage.bye());
      }
    }
    await _releaseAll();
  }

  bool _alive(int generation) => _running && generation == _generation;

  Future<void> _onSignal(SessionInbound inbound) async {
    if (!_running) return;
    final message = inbound.message;
    if (message is HelloMessage) {
      await _onHello(inbound.client);
      return;
    }
    final sessionId = inbound.client.sessionId;
    if (sessionId == null) return;
    final parent = _parents[sessionId];
    if (parent == null) return;
    if (message is AnswerMessage) {
      await parent.link?.handleAnswer(message.sdp);
      return;
    }
    if (message is ByeMessage) {
      await _dropParent(sessionId, goneForGood: true);
    }
  }

  Future<void> _onHello(SessionClientHandle handle) async {
    final sessionId = handle.sessionId;
    if (sessionId == null) return;
    final existing = _parents[sessionId];
    if (existing != null) {
      existing.dropTimer?.cancel();
      existing.dropTimer = null;
      existing.handle = handle;
      existing.link?.setSocketOpen(true);
      existing.resumeStatus = true;
      await _ensureCamera();
      await _openLink(existing, handle);
      _emit();
      return;
    }
    await _ensureCamera();
    final parent = _BabyParent(
      sessionId: sessionId,
      parentId: handle.parentId ?? '',
      handle: handle,
      cry: CryJudge(
        clock: clock,
        platform: cryPlatform,
        sensitivity: SensitivityLevel.medium,
      ),
      motion: MotionJudge(
        clock: clock,
        sensitivity: SensitivityLevel.low,
        scene: _scene,
      ),
      protocol: ControlProtocol(
        CommandLimiter(clock),
        side: ControlSide.baby,
      ),
    );
    _parents[sessionId] = parent;
    await _openLink(parent, handle);
    await _setBusy();
    _emit();
  }

  Future<void> _openLink(_BabyParent parent, SessionClientHandle handle) async {
    await parent.link?.close();
    await parent.channelSub?.cancel();
    final stream = capture.current?.stream;
    final media = mediaFactory(
      localStream: stream is MediaStream ? stream : null,
    );
    parent.media = media;
    late final PeerLink link;
    link = PeerLink(
      media: media,
      clock: clock,
      baby: true,
      onOffer: (sdp, restart) {
        final server = _server;
        if (server == null) return;
        unawaited(
          server.send(
            handle,
            SessionMessage.offer(sdp: sdp, restart: restart),
          ),
        );
      },
    );
    parent.link = link;
    parent.channelSub = media.channelMessages.listen(
      (text) => _onControl(parent, text),
    );
    parent.settingsSent = false;
    await link.start();
  }

  void _onControl(_BabyParent parent, String text) {
    final message = parent.protocol.read(text);
    if (message == null) return;
    if (message is SettingsMessage) {
      parent.cry.sensitivity = message.cry;
      parent.motion.sensitivity = message.move;
      _autoNight = message.autoNight;
      _night.setAutoNight(message.autoNight);
    } else if (message is TorchMessage) {
      unawaited(_setTorch(message.on));
    } else if (message is NightMessage) {
      _night.setManualNight(message.on);
      unawaited(_applyNight());
    }
  }

  Future<void> _onLeft(SessionLeft left) async {
    final sessionId = left.sessionId;
    if (sessionId == null) return;
    if (left.bye) {
      await _dropParent(sessionId, goneForGood: true);
      return;
    }
    final parent = _parents[sessionId];
    if (parent == null) return;
    parent.link?.setSocketOpen(false);
    parent.handle = null;
    parent.dropTimer?.cancel();
    parent.dropTimer = clock.once(dropHold, () {
      unawaited(_dropParent(sessionId, goneForGood: true));
    });
    _emit();
  }

  Future<void> _dropParent(String sessionId, {required bool goneForGood}) async {
    final parent = _parents.remove(sessionId);
    if (parent == null) return;
    parent.dropTimer?.cancel();
    await parent.channelSub?.cancel();
    await parent.link?.close();
    _cryWas.remove(sessionId);
    _moveWas.remove(sessionId);
    if (_connectedParents.isEmpty && _heldParents.isEmpty) {
      await _stopWatching();
    } else {
      await _setBusy();
    }
    _emit();
  }

  List<_BabyParent> get _connectedParents =>
      _parents.values.where((parent) => parent.handle != null).toList();

  List<_BabyParent> get _heldParents =>
      _parents.values.where((parent) => parent.handle == null).toList();

  Future<void> _ensureCamera() async {
    if (capture.current != null) return;
    try {
      final opened = await capture.open();
      _torchAvailable = await capture.hasTorch();
      final video = opened.videoTrackId;
      final audio = opened.audioTrackId;
      if (video != null && audio != null) {
        await guardNativeVoid(
          () => native.startAnalysis(
            videoTrackId: video,
            audioTrackId: audio,
          ),
        );
      }
      _markScene();
    } catch (_) {
      _cameraOk = false;
      _micOk = false;
    }
  }

  Future<void> _stopWatching() async {
    await _setTorch(false);
    await guardNativeVoid(native.stopAnalysis);
    await capture.close();
    _nightTrack = false;
    await _setBusy();
  }

  Future<void> _setBusy() async {
    if (!_running || _babyId.isEmpty) return;
    await discovery.startBroadcast(
      id: _babyId,
      name: _name,
      port: _port,
      busy: _parents.isNotEmpty,
    );
    await _refreshQr();
  }

  Future<void> _refreshQr() async {
    final addresses = await discovery.localAddresses();
    _qr = discovery.buildQr(
      id: _babyId,
      addresses: addresses,
      port: _port,
      name: _name,
    );
  }

  void _onNative(NativeEvent event) {
    if (!_running) return;
    switch (event) {
      case CryMeasured(:final score):
        for (final parent in _parents.values) {
          parent.cry.addScore(score);
        }
        _emitCryEdges();
      case MotionMeasured(:final share):
        for (final parent in _parents.values) {
          parent.motion.addShare(share);
        }
        _wake.addShare(share);
        _emitMotionEdges();
      case LumaMeasured(:final mean):
        _night.onLuma(mean.round());
        unawaited(_applyNight());
      case BatteryChanged(:final level, :final charging):
        _battery = level;
        _charging = charging;
        _broadcastStatus();
      case CameraFramesStopped():
        _cameraOk = false;
        _broadcastStatus();
      case MicSamplesStopped():
        _micOk = false;
        _broadcastStatus();
      case LoudnessMeasured(:final level):
        _level = level.clamp(0, 1);
      case CryDetectorUnavailable():
        break;
      default:
        break;
    }
  }

  void _tickCries() {
    for (final parent in _parents.values) {
      parent.cry.tick();
    }
    _emitCryEdges();
  }

  void _emitCryEdges() {
    for (final parent in _connectedParents) {
      final was = _cryWas[parent.sessionId] ?? false;
      final now = parent.cry.crying;
      if (!was && now) {
        unawaited(
          _sendControl(
            parent,
            PeerMessage.event(
              id: _eventId++,
              kind: EventKind.cry,
              at: _atMs(),
              ms: null,
            ),
          ),
        );
      } else if (was && !now) {
        unawaited(
          _sendControl(
            parent,
            PeerMessage.event(
              id: _eventId++,
              kind: EventKind.cry,
              at: _atMs(),
              ms: 0,
            ),
          ),
        );
      }
      _cryWas[parent.sessionId] = now;
    }
    _broadcastStatus();
  }

  void _emitMotionEdges() {
    for (final parent in _connectedParents) {
      final was = _moveWas[parent.sessionId] ?? false;
      final now = parent.motion.moving;
      if (!was && now) {
        unawaited(
          _sendControl(
            parent,
            PeerMessage.event(
              id: _eventId++,
              kind: EventKind.move,
              at: _atMs(),
              ms: null,
            ),
          ),
        );
      }
      _moveWas[parent.sessionId] = now;
    }
    final waking = _wake.waking;
    if (!_wakeWas && waking) {
      for (final parent in _connectedParents) {
        unawaited(
          _sendControl(
            parent,
            PeerMessage.event(
              id: _eventId++,
              kind: EventKind.wake,
              at: _atMs(),
              ms: null,
            ),
          ),
        );
      }
    }
    _wakeWas = waking;
  }

  int _atMs() {
    final start = _sessionStart ?? clock.now();
    final ms = clock.now().difference(start).inMilliseconds;
    if (ms < 0) return 0;
    if (ms > peerEventMaxMs) return peerEventMaxMs;
    return ms;
  }

  void _broadcastStatus() {
    for (final parent in _connectedParents) {
      if (parent.media?.channelOpen != true) continue;
      unawaited(_sendControl(parent, _statusFor(parent)));
      parent.resumeStatus = false;
    }
  }

  void _broadcastLevel() {
    for (final parent in _connectedParents) {
      if (parent.media?.channelOpen != true) continue;
      unawaited(_sendControl(parent, PeerMessage.level(v: _level)));
    }
  }

  PeerMessage _statusFor(_BabyParent parent) {
    return PeerMessage.status(
      battery: _battery,
      charging: _charging,
      camera: _cameraOk,
      mic: _micOk,
      torch: !_torchAvailable
          ? TorchState.none
          : (_torchOn ? TorchState.on : TorchState.off),
      night: _night.state.nightOn,
      nightAuto: _autoNight,
      crying: parent.cry.crying,
    );
  }

  Future<void> _sendControl(_BabyParent parent, PeerMessage message) async {
    final encoded = parent.protocol.write(message);
    if (encoded == null) return;
    try {
      await parent.media?.sendChannel(encoded);
    } catch (_) {}
  }

  Future<void> _setTorch(bool on) async {
    if (_connectedParents.isEmpty) on = false;
    _torchTimer?.cancel();
    _torchTimer = null;
    if (on) {
      final ok = await capture.setTorch(true);
      _torchOn = ok;
      if (ok) {
        _torchTimer = clock.once(torchLimit, () {
          unawaited(_setTorch(false));
        });
      }
    } else {
      await capture.setTorch(false);
      _torchOn = false;
    }
    _night.setTorch(_torchOn);
    _markScene();
    _broadcastStatus();
    _emit();
  }

  Future<void> _applyNight() async {
    final on = _night.state.nightOn;
    await guardNativeVoid(() => native.setNightProcessing(on));
    final exposure = await guardNative(() => native.setNightExposure(on));
    if (on && exposure == false && !_nightTrack) {
      await _switchNightTrack(true);
    } else if (!on && _nightTrack) {
      await _switchNightTrack(false);
    }
    if (_night.state.glowOn) {
      await guardNativeVoid(() => native.setScreenBrightness(0.35));
    } else {
      await guardNativeVoid(() => native.setScreenBrightness(null));
    }
    _emit();
  }

  Future<void> _switchNightTrack(bool night) async {
    try {
      final opened = await capture.open(fps: night ? 10 : 24);
      final track = opened.videoTrack;
      final stream = opened.stream;
      if (track != null && stream != null) {
        for (final parent in _parents.values) {
          await parent.media?.replaceVideoTrack(track, stream);
        }
      }
      final video = opened.videoTrackId;
      if (video != null) {
        await guardNativeVoid(() => native.moveAnalysisToVideoTrack(video));
      }
      _nightTrack = night;
      _markScene();
    } catch (_) {}
  }

  void _markScene() {
    _scene.markChange();
    for (final parent in _parents.values) {
      parent.motion.onSceneChange();
    }
    _wake.onSceneChange();
  }

  void _emit() {
    _snapshot = BabySessionSnapshot(
      running: _running,
      watching: _connectedParents.length,
      held: _heldParents.length,
      glow: _night.state.glowOn,
      nightOn: _night.state.nightOn,
      torchOn: _torchOn,
      port: _port,
      babyId: _babyId,
      qr: _qr,
    );
    if (!_snapshots.isClosed) _snapshots.add(_snapshot);
  }

  Future<void> _releaseAll() async {
    _statusTimer?.cancel();
    _levelTimer?.cancel();
    _cryTimer?.cancel();
    _torchTimer?.cancel();
    _statusTimer = null;
    _levelTimer = null;
    _cryTimer = null;
    _torchTimer = null;
    await _messages?.cancel();
    await _left?.cancel();
    await _nativeEvents?.cancel();
    _messages = null;
    _left = null;
    _nativeEvents = null;
    for (final parent in List<_BabyParent>.from(_parents.values)) {
      parent.dropTimer?.cancel();
      await parent.channelSub?.cancel();
      await parent.link?.close();
    }
    _parents.clear();
    await _setTorch(false);
    await guardNativeVoid(native.stopAnalysis);
    await capture.close();
    await discovery.stopBroadcast();
    await _server?.stop();
    _server = null;
    await guardNativeVoid(native.stopService);
    await guardNativeVoid(() => native.setKeepScreenOn(false));
    await guardNativeVoid(() => native.setScreenBrightness(null));
    await guardNativeVoid(() => native.watchBattery(false));
    _snapshot = BabySessionSnapshot.idle;
    if (!_snapshots.isClosed) _snapshots.add(_snapshot);
  }
}

class _BabyParent {
  _BabyParent({
    required this.sessionId,
    required this.parentId,
    required this.handle,
    required this.cry,
    required this.motion,
    required this.protocol,
  });

  final String sessionId;
  final String parentId;
  SessionClientHandle? handle;
  final CryJudge cry;
  final MotionJudge motion;
  final ControlProtocol protocol;
  PeerMedia? media;
  PeerLink? link;
  StreamSubscription<String>? channelSub;
  Timer? dropTimer;
  var resumeStatus = false;
  var settingsSent = false;
}
