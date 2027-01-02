import 'dart:async';

import 'package:nunu_native/nunu_native.dart';

import '../../../core/permissions/app_permissions.dart';
import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../../session/data/session_server.dart';
import '../../session/domain/discovery_repository.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
import '../../session/domain/session_message.dart';
import '../../session/domain/torch_state.dart';
import '../domain/baby_session_repository.dart';
import '../domain/cry_judge.dart';
import '../domain/scene_quiet.dart';
import 'baby_camera.dart';
import 'baby_capture.dart';
import 'baby_events.dart';
import 'baby_parent.dart';
import 'baby_parents.dart';
import 'night_control.dart';

const Duration statusEvery = Duration(seconds: 2);
const Duration cryTickEvery = Duration(milliseconds: 500);
const Duration parentSettledAfter = Duration(seconds: 5);

typedef SessionServerFactory = SessionServer Function(String deviceName);
typedef MediaAllowed = Future<BabyMediaAccess> Function();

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
  }) : serverFactory =
           serverFactory ?? ((name) => SessionServer(deviceName: name)),
       mediaAllowed = mediaAllowed ?? _alwaysAllowed,
       _scene = SceneQuiet(clock),
       camera = BabyCamera(clock: clock, capture: capture, native: native) {
    babyEvents = BabyEvents(clock: clock, scene: _scene);
    night = NightControl(
      clock: clock,
      native: native,
      camera: camera,
      scene: _scene,
    );
    parents = BabyParents(
      clock: clock,
      mediaFactory: mediaFactory,
      scene: _scene,
      cryPlatform: cryPlatform,
      camera: camera,
      night: night,
      serverOf: () => _server,
      streamOf: () => capture.current?.stream,
      running: () => _running,
      onChanged: emit,
      onBusy: _setBusy,
      onCommand: _onCommand,
      buildStatus: _buildStatus,
      onLive: camera.cancelMicTest,
    );
    camera.onReopened = _relinkParents;
    camera.canReopen = _canReopenDead;
    camera.micNeeded = _micNeeded;
    camera.parentsPresent = () => parents.isNotEmpty;
    camera.onChange = () {
      night.setLamp(camera.lampBrightness);
      night.setTorch(camera.torchOn);
      _broadcastStatus();
      emit();
    };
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
  late final BabyEvents babyEvents;
  late final BabyParents parents;

  final _snapshots = StreamController<BabySessionSnapshot>.broadcast();
  BabySessionSnapshot _snapshot = BabySessionSnapshot.idle;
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
  var _inFront = true;
  String _babyId = '';
  String _name = 'Nunu';
  String _qr = '';
  int _port = 0;
  BabyStartFault? _startFault;
  bool? _busyNow;

  static Future<BabyMediaAccess> _alwaysAllowed() async =>
      (camera: true, microphone: true);

  @override
  Stream<BabySessionSnapshot> get snapshots => _snapshots.stream;

  @override
  BabySessionSnapshot get snapshot => _snapshot;

  @override
  Object? get previewStream => capture.preview ?? capture.current?.stream;

  @override
  void notePicture() => camera.notePicture();

  @override
  Future<void> start() async {
    if (_running) return;
    final generation = ++_generation;
    camera.beginOpenClock();
    final access = await mediaAllowed();
    camera.notePermissions();
    if (!access.camera) {
      _startFault = BabyStartFault.media;
      emit();
      return;
    }
    if (generation != _generation) return;
    _startFault = null;
    camera.microphoneAllowed = access.microphone;
    night.reset();
    babyEvents.reset();
    _running = true;
    try {
      await _startBody(generation);
    } catch (_) {
      _startFault = BabyStartFault.start;
      _running = false;
      await _releaseAll();
      emit();
      rethrow;
    }
  }

  Future<void> _startBody(int generation) async {
    _nativeEvents = native.events.listen(_onNative);
    unawaited(camera.ensureOpen());
    await guardNativeVoid(() => native.setKeepScreenOn(true));
    if (!await _stillStarting(generation)) return;
    await guardNativeVoid(() => native.watchBattery(true));
    if (!await _stillStarting(generation)) return;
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
    _busyNow = false;
    if (!await _stillStarting(generation)) return;
    await guardNativeVoid(
      () => native.startService(role: MonitorRole.baby, title: 'Nunu'),
    );
    if (!await _stillStarting(generation)) return;
    _statusTimer = clock.periodic(statusEvery, () {
      camera.checkMic();
      _broadcastStatus();
    });
    _levelTimer = clock.periodic(
      const Duration(milliseconds: 200),
      _broadcastLevel,
    );
    _cryTimer = clock.periodic(cryTickEvery, _tickCries);
    emit();
  }

  @override
  Future<void> retryMic() async {
    if (!_running) return;
    final access = await mediaAllowed();
    if (!_running) return;
    await camera.retryMic(allowed: access.microphone);
  }

  @override
  void setDimmed(bool dimmed) => night.setDimmed(dimmed);

  @override
  void setInFront(bool inFront) {
    if (_inFront == inFront) return;
    _inFront = inFront;
    unawaited(() async {
      await camera.setPaused(!inFront);
      _broadcastStatus();
    }());
    _broadcastStatus();
  }

  @override
  Future<void> end() async {
    if (!_running && _server == null && parents.isEmpty) return;
    _generation += 1;
    _running = false;
    for (final parent in List<BabyParent>.from(parents.all)) {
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
      await parents.hello(inbound.client);
      return;
    }
    final sessionId = inbound.client.sessionId;
    if (sessionId == null) return;
    final parent = parents[sessionId];
    if (parent == null) return;
    if (message is AnswerMessage) {
      await parent.link?.handleAnswer(message.sdp);
      return;
    }
    if (message is ByeMessage) {
      await parents.drop(sessionId);
    }
  }

  Future<void> _onLeft(SessionLeft left) => parents.left(left);

  Future<void> _dropParent(String sessionId) => parents.drop(sessionId);

  Future<void> _setBusy() async {
    if (!_running || _babyId.isEmpty) return;
    final busy = parents.connected.length >= 3;
    if (_busyNow == busy) return;
    _busyNow = busy;
    await discovery.startBroadcast(
      id: _babyId,
      name: _name,
      port: _port,
      busy: busy,
    );
    await _refreshQr();
  }

  bool _canReopenDead() {
    if (parents.all.isEmpty) return true;
    final now = clock.uptime();
    for (final parent in parents.all) {
      final since = parent.liveSince;
      if (!parent.linkLive || since == null) continue;
      if (now - since >= parentSettledAfter) return true;
    }
    return false;
  }

  bool _micNeeded() {
    final now = clock.uptime();
    return parents.all.any((parent) {
      final since = parent.linkSince;
      return parent.linkLive &&
          since != null &&
          now - since >= parentSettledAfter;
    });
  }

  bool _settled(BabyParent parent) {
    final since = parent.liveSince;
    if (since == null) return false;
    return clock.uptime() - since >= parentSettledAfter;
  }

  bool _cameraOk(BabyParent parent) {
    if (camera.paused) return true;
    if (camera.cameraOk) return true;
    if (capture.current == null) return false;
    return !_settled(parent);
  }

  bool _micOk(BabyParent parent) {
    if (camera.micOk) return true;
    if (camera.micAbsent) return false;
    if (capture.current == null) return false;
    return !_settled(parent);
  }

  PeerMessage _buildStatus(BabyParent parent, bool crying) =>
      PeerMessage.status(
        battery: _battery,
        charging: _charging,
        camera: _cameraOk(parent),
        mic: _micOk(parent),
        torch: !camera.torchAvailable
            ? TorchState.none
            : (camera.torchOn ? TorchState.on : TorchState.off),
        night: night.state.nightOn,
        nightAuto: _autoNight,
        crying: crying,
        paused: camera.paused,
        torchLevel: camera.light.hasFlash && !camera.light.adjustable
            ? null
            : camera.torchLevel,
      );

  void _onCommand(BabyParent parent, PeerMessage message) {
    if (message is SettingsMessage) {
      parent.cry.sensitivity = message.cry;
      parent.motion.sensitivity = message.move;
      _autoNight = message.autoNight;
      night.setAutoNight(message.autoNight);
    } else if (message is TorchMessage) {
      unawaited(_setTorch(message.on, message.level));
    } else if (message is NightMessage) {
      night.setManualNight(message.on);
    }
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
        babyEvents.addCry(parents.all, score);
        unawaited(babyEvents.emitCry(parents.all));
      case MotionMeasured(:final share):
        if (camera.paused) break;
        babyEvents.addMotion(parents.all, share);
        unawaited(babyEvents.emitMotion(parents.connected));
      case LumaMeasured(:final mean, :final seen):
        night.onLuma(mean.round(), seen: seen.round());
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
    babyEvents.tick(parents.all);
    unawaited(babyEvents.emitCry(parents.all));
  }

  void _broadcastStatus() {
    parents.forEach((parent) {
      if (!parent.channelOpen) return;
      unawaited(parent.sendStatus());
    });
  }

  void _broadcastLevel() {
    parents.forEach((parent) {
      if (!parent.channelOpen) return;
      unawaited(parent.send(PeerMessage.level(v: _level)));
    });
  }

  Future<void> _setTorch(bool on, double level) async {
    await camera.setTorch(on, level: level);
    _scene.markChange();
    babyEvents.sceneChange(parents.all);
    _broadcastStatus();
    emit();
  }

  Future<void> _relinkParents() async {
    final stream = capture.current?.stream;
    for (final parent in List<BabyParent>.from(parents.all)) {
      if (parent.handle == null) {
        await parent.closeLink();
        continue;
      }
      await parent.openLink(stream);
    }
    await night.restoreExposure();
  }

  void emit() {
    _snapshot = BabySessionSnapshot(
      running: _running,
      watching: parents.connected.length,
      held: parents.length - parents.connected.length,
      glow: parents.connected.isNotEmpty && night.state.glowOn,
      nightOn: night.state.nightOn,
      torchOn: camera.torchOn,
      lamp: camera.lampOn,
      cameraOk: camera.cameraOk,
      cameraOpen: capture.current?.stream != null,
      previewReady: capture.preview != null,
      mic: camera.mic,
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
    await parents.closeAll();
    await camera.close();
    await night.close();
    await discovery.stopBroadcast();
    await _server?.stop();
    _server = null;
    await guardNativeVoid(native.stopService);
    await guardNativeVoid(() => native.setKeepScreenOn(false));
    await guardNativeVoid(() => native.watchBattery(false));
    _busyNow = null;
    _snapshot = BabySessionSnapshot.idle;
    if (!_snapshots.isClosed) _snapshots.add(_snapshot);
  }
}
