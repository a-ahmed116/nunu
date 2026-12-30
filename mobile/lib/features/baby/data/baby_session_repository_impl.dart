import 'dart:async';

import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../../session/data/session_server.dart';
import '../../session/domain/discovery_repository.dart';
import '../../session/domain/event_kind.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
import '../../session/domain/session_message.dart';
import '../../session/domain/torch_state.dart';
import '../domain/baby_session_repository.dart';
import '../domain/cry_judge.dart';
import '../domain/scene_quiet.dart';
import '../domain/wake_judge.dart';
import 'baby_camera.dart';
import 'baby_capture.dart';
import 'baby_parent.dart';
import 'night_control.dart';

const Duration statusEvery = Duration(seconds: 2);
const Duration cryTickEvery = Duration(milliseconds: 500);

typedef SessionServerFactory = SessionServer Function(String deviceName);
typedef MediaAllowed = Future<bool> Function();

class BabySessionRepositoryImpl implements BabySessionRepository {
  BabySessionRepositoryImpl({
    required this.clock,
    required this.native,
    required this.discovery,
    required this.capture,
    required this.mediaFactory,
    required this.cryPlatform,
    SessionServerFactory? serverFactory,
    MediaAllowed? mediaAllowed,
  })  : serverFactory =
            serverFactory ?? ((name) => SessionServer(deviceName: name)),
        mediaAllowed = mediaAllowed ?? _alwaysAllowed,
        _scene = SceneQuiet(clock),
        camera = BabyCamera(clock: clock, capture: capture, native: native) {
    night = NightControl(clock: clock, native: native, camera: camera);
    camera.onVideoSwapped = _replaceVideo;
    camera.onReopened = _relinkParents;
    camera.onChange = _broadcastStatus;
    camera.onTorch = night.setTorch;
    night.onChange = () {
      _broadcastStatus();
      emit();
    };
  }

  final Clock clock;
  final NunuNative native;
  final DiscoveryRepository discovery;
  final BabyCapture capture;
  final PeerMediaFactory mediaFactory;
  final CryPlatform cryPlatform;
  final SessionServerFactory serverFactory;
  final MediaAllowed mediaAllowed;
  final SceneQuiet _scene;
  final BabyCamera camera;
  late final NightControl night;
  late WakeJudge _wake;

  final _snapshots = StreamController<BabySessionSnapshot>.broadcast();
  BabySessionSnapshot _snapshot = BabySessionSnapshot.idle;
  final Map<String, BabyParent> _parents = {};
  SessionServer? _server;
  StreamSubscription<SessionInbound>? _messages;
  StreamSubscription<SessionLeft>? _left;
  StreamSubscription<String>? _forgotten;
  StreamSubscription<NativeEvent>? _nativeEvents;
  Timer? _statusTimer;
  Timer? _levelTimer;
  Timer? _cryTimer;
  int _generation = 0;
  var _running = false;
  double? _battery;
  var _charging = false;
  var _level = 0.0;
  var _autoNight = true;
  var _wakeWas = false;
  String _babyId = '';
  String _name = 'Nunu';
  String _qr = '';
  int _port = 0;
  String? _startFault;

  static Future<bool> _alwaysAllowed() async => true;

  @override
  Stream<BabySessionSnapshot> get snapshots => _snapshots.stream;

  @override
  BabySessionSnapshot get snapshot => _snapshot;

  @override
  Future<void> start() async {
    if (_running) return;
    final generation = ++_generation;
    if (!await mediaAllowed()) {
      _startFault = 'media';
      emit();
      return;
    }
    if (generation != _generation) return;
    _startFault = null;
    night.reset();
    _wake = WakeJudge(clock, scene: _scene);
    _running = true;
    try {
      await _startBody(generation);
    } catch (_) {
      _startFault = 'start';
      _running = false;
      await _releaseAll();
      emit();
      rethrow;
    }
  }

  Future<void> _startBody(int generation) async {
    await guardNativeVoid(() => native.setKeepScreenOn(true));
    if (!await _stillStarting(generation)) return;
    await guardNativeVoid(() => native.watchBattery(true));
    if (!await _stillStarting(generation)) return;
    _nativeEvents = native.events.listen(_onNative);
    _name = await discovery.deviceName();
    if (!await _stillStarting(generation)) return;
    final server = serverFactory(_name);
    _server = server;
    await server.start();
    if (!await _stillStarting(generation)) return;
    _port = server.port;
    _babyId = discovery.newId();
    _messages = server.messages.listen((inbound) {
      unawaited(_onSignal(inbound));
    });
    _left = server.left.listen((left) {
      unawaited(_onLeft(left));
    });
    _forgotten = server.forgotten.listen((sessionId) {
      unawaited(_dropParent(sessionId));
    });
    await _refreshQr();
    if (!await _stillStarting(generation)) return;
    await discovery.startBroadcast(
      id: _babyId,
      name: _name,
      port: _port,
      busy: false,
    );
    if (!await _stillStarting(generation)) return;
    await guardNativeVoid(
      () => native.startService(role: MonitorRole.baby, title: 'Nunu'),
    );
    if (!await _stillStarting(generation)) return;
    _statusTimer = clock.periodic(statusEvery, _broadcastStatus);
    _levelTimer =
        clock.periodic(const Duration(milliseconds: 200), _broadcastLevel);
    _cryTimer = clock.periodic(cryTickEvery, _tickCries);
    emit();
  }

  @override
  Future<void> end() async {
    if (!_running && _server == null && _parents.isEmpty) return;
    _generation += 1;
    _running = false;
    for (final parent in List<BabyParent>.from(_parents.values)) {
      await parent.send(const PeerMessage.end());
      final handle = parent.handle;
      final server = _server;
      if (handle != null && server != null) {
        await server.send(handle, const SessionMessage.bye());
      }
    }
    await _releaseAll();
  }

  bool _alive(int generation) => _running && generation == _generation;

  Future<bool> _stillStarting(int generation) async {
    if (_alive(generation)) return true;
    if (!_running) await _releaseAll();
    return false;
  }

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
      await _dropParent(sessionId);
    }
  }

  Future<void> _onHello(SessionClientHandle handle) async {
    final sessionId = handle.sessionId;
    if (sessionId == null) return;
    var parent = _parents[sessionId];
    final resume = parent != null;
    parent ??= BabyParent(
      sessionId: sessionId,
      parentId: handle.parentId ?? '',
      clock: clock,
      mediaFactory: mediaFactory,
      scene: _scene,
      cryPlatform: cryPlatform,
      sendSignal: (client, message) async {
        await _server?.send(client, message);
      },
    );
    parent.onCommand = (command) => _onCommand(parent!, command);
    parent.buildStatus = (crying) => PeerMessage.status(
          battery: _battery,
          charging: _charging,
          camera: camera.cameraOk,
          mic: camera.micOk,
          torch: !camera.torchAvailable
              ? TorchState.none
              : (camera.torchOn ? TorchState.on : TorchState.off),
          night: night.state.nightOn,
          nightAuto: _autoNight,
          crying: crying,
        );
    _parents[sessionId] = parent;
    camera.setWatching(_parents.isNotEmpty);
    await camera.ensureOpen();
    if (!_running || !_parents.containsKey(sessionId)) return;
    if (handle.left) {
      if (resume) {
        parent.holdDrop(() {
          unawaited(_dropParent(sessionId));
        });
      } else {
        await _dropParent(sessionId);
      }
      return;
    }
    await parent.attach(
      handle,
      localStream: capture.current?.stream,
      keepLink: resume && parent.linkLive,
    );
    await _setBusy();
    emit();
  }

  void _onCommand(BabyParent parent, PeerMessage message) {
    if (message is SettingsMessage) {
      parent.cry.sensitivity = message.cry;
      parent.motion.sensitivity = message.move;
      _autoNight = message.autoNight;
      night.setAutoNight(message.autoNight);
    } else if (message is TorchMessage) {
      unawaited(_setTorch(message.on));
    } else if (message is NightMessage) {
      night.setManualNight(message.on);
    }
  }

  Future<void> _onLeft(SessionLeft left) async {
    final sessionId = left.sessionId;
    if (sessionId == null) return;
    if (left.bye) {
      await _dropParent(sessionId);
      return;
    }
    final parent = _parents[sessionId];
    if (parent == null) return;
    parent.holdDrop(() {
      unawaited(_dropParent(sessionId));
    });
    camera.setWatching(_parents.isNotEmpty);
    emit();
  }

  Future<void> _dropParent(String sessionId) async {
    final parent = _parents.remove(sessionId);
    if (parent == null) return;
    await parent.close();
    camera.setWatching(_parents.isNotEmpty);
    if (_parents.isEmpty) {
      await camera.close();
      await night.close();
    }
    await _setBusy();
    emit();
  }

  List<BabyParent> get _connected =>
      _parents.values.where((parent) => parent.connected).toList();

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
        unawaited(_emitCryEdges());
      case MotionMeasured(:final share):
        for (final parent in _parents.values) {
          parent.motion.addShare(share);
        }
        _wake.addShare(share);
        unawaited(_emitMotionEdges());
      case LumaMeasured(:final mean):
        night.onLuma(mean.round());
      case LoudnessMeasured(:final level):
        camera.onLoudness();
        _level = level.clamp(0, 1);
      case BatteryChanged(:final level, :final charging):
        _battery = level;
        _charging = charging;
        _broadcastStatus();
      case CameraFramesStopped():
        camera.onCameraStopped();
      case MicSamplesStopped():
        camera.onMicStopped();
      default:
        break;
    }
  }

  void _tickCries() {
    for (final parent in _parents.values) {
      parent.cry.tick();
    }
    unawaited(_emitCryEdges());
  }

  Future<void> _emitCryEdges() async {
    for (final parent in List<BabyParent>.from(_parents.values)) {
      await parent.emitCryEdges();
    }
  }

  Future<void> _emitMotionEdges() async {
    for (final parent in List<BabyParent>.from(_connected)) {
      await parent.emitMoveEdge();
    }
    final waking = _wake.waking;
    if (!_wakeWas && waking) {
      _wakeWas = true;
      for (final parent in List<BabyParent>.from(_connected)) {
        await parent.send(
          PeerMessage.event(
            id: parent.eventId++,
            kind: EventKind.wake,
            at: parent.atMs(),
            ms: null,
          ),
        );
      }
    }
    _wakeWas = waking;
  }

  void _broadcastStatus() {
    for (final parent in _parents.values) {
      if (!parent.channelOpen) continue;
      unawaited(parent.sendStatus());
    }
  }

  void _broadcastLevel() {
    for (final parent in _parents.values) {
      if (!parent.channelOpen) continue;
      unawaited(parent.send(PeerMessage.level(v: _level)));
    }
  }

  Future<void> _setTorch(bool on) async {
    await camera.setTorch(on);
    _scene.markChange();
    for (final parent in List<BabyParent>.from(_parents.values)) {
      parent.motion.onSceneChange();
    }
    _wake.onSceneChange();
    _broadcastStatus();
    emit();
  }

  Future<void> _relinkParents() async {
    final stream = capture.current?.stream;
    for (final parent in List<BabyParent>.from(_parents.values)) {
      if (parent.handle == null) continue;
      await parent.openLink(stream);
    }
    if (night.state.nightOn) night.retryTrack();
  }

  Future<void> _replaceVideo(CapturedMedia media) async {
    final track = media.videoTrack;
    final stream = media.stream;
    if (track == null || stream == null) return;
    for (final parent in List<BabyParent>.from(_parents.values)) {
      await parent.media?.replaceVideoTrack(track, stream);
    }
    _scene.markChange();
  }

  void emit() {
    _snapshot = BabySessionSnapshot(
      running: _running,
      watching: _connected.length,
      held: _parents.length - _connected.length,
      glow: night.state.glowOn,
      nightOn: night.state.nightOn,
      torchOn: camera.torchOn,
      port: _port,
      babyId: _babyId,
      qr: _qr,
      startFault: _startFault,
    );
    if (!_snapshots.isClosed) _snapshots.add(_snapshot);
  }

  Future<void> _releaseAll() async {
    _statusTimer?.cancel();
    _levelTimer?.cancel();
    _cryTimer?.cancel();
    _statusTimer = null;
    _levelTimer = null;
    _cryTimer = null;
    await _messages?.cancel();
    await _left?.cancel();
    await _forgotten?.cancel();
    await _nativeEvents?.cancel();
    _messages = null;
    _left = null;
    _forgotten = null;
    _nativeEvents = null;
    for (final parent in List<BabyParent>.from(_parents.values)) {
      await parent.close();
    }
    _parents.clear();
    await camera.close();
    await night.close();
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
