import 'dart:async';

import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../../session/data/session_client.dart';
import '../../session/domain/command_limiter.dart';
import '../../session/domain/control_protocol.dart';
import '../../session/domain/discovery_repository.dart';
import '../../session/domain/event_kind.dart';
import '../../session/domain/link_state.dart';
import '../../session/domain/nearby_phone.dart';
import '../../session/domain/peer_link.dart';
import '../../session/domain/peer_media.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
import '../../session/domain/session_message.dart';
import '../../session/domain/torch_state.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/alert_limiter.dart';
import '../domain/battery_alerts.dart';
import '../domain/connection_timer.dart';
import '../domain/night_log.dart';
import '../domain/parent_session_repository.dart';
import '../domain/watchdog.dart';
import 'parent_alerts.dart';

const Duration parentReconnectEvery = Duration(seconds: 2);
const Duration parentConnectTimeout = Duration(seconds: 15);

typedef SessionClientFactory = SessionClient Function();

class ParentSessionRepositoryImpl implements ParentSessionRepository {
  ParentSessionRepositoryImpl({
    required this.clock,
    required this.native,
    required this.discovery,
    required this.mediaFactory,
    required this.alerts,
    SessionClientFactory? clientFactory,
    AppSettings? settings,
  })  : clientFactory = clientFactory ?? SessionClient.new,
        settings = settings ?? AppSettings.defaults(),
        _watchdog = Watchdog(clock),
        _timer = ConnectionTimer(clock),
        _log = NightLog(),
        _limiter = AlertLimiter(clock),
        _protocol = ControlProtocol(
          CommandLimiter(clock),
          side: ControlSide.parent,
        );

  final Clock clock;
  final NunuNative native;
  final DiscoveryRepository discovery;
  final PeerMediaFactory mediaFactory;
  final ParentAlerts alerts;
  final SessionClientFactory clientFactory;
  AppSettings settings;

  final _snapshots = StreamController<ParentSessionSnapshot>.broadcast();
  ParentSessionSnapshot _snapshot = ParentSessionSnapshot.idle;
  final Watchdog _watchdog;
  final ConnectionTimer _timer;
  final NightLog _log;
  final AlertLimiter _limiter;
  ControlProtocol _protocol;
  SessionClient? _client;
  StreamSubscription<SessionMessage>? _clientSub;
  StreamSubscription<void>? _closedSub;
  StreamSubscription<String>? _channelSub;
  StreamSubscription<List<NearbyPhone>>? _phonesSub;
  PeerMedia? _media;
  PeerLink? _link;
  NearbyPhone? _phone;
  String? _sessionId;
  String _parentId = '';
  DateTime? _sessionStart;
  Timer? _reconnect;
  Timer? _connectTimeout;
  int _generation = 0;
  var _finding = false;
  var _connecting = false;
  var _inSession = false;
  var _endedClean = false;
  var _unreachable = false;
  var _inFront = true;
  var _crying = false;
  Duration? _cryingUntil;
  var _sirenPlaying = false;
  double? _battery;
  var _charging = false;
  var _torch = TorchState.none;
  var _nightOn = false;
  var _nightAuto = true;
  var _level = 0.0;
  var _firedBattery = <int>[];
  LinkState _linkState = LinkState.connecting;
  String? _pendingOffer;

  @override
  Stream<ParentSessionSnapshot> get snapshots => _snapshots.stream;

  @override
  ParentSessionSnapshot get snapshot => _snapshot;

  @override
  Stream<List<NearbyPhone>> get phones => discovery.phones;

  @override
  Future<void> startFind() async {
    _finding = true;
    _parentId = discovery.newId();
    _phonesSub ??= discovery.phones.listen((_) {});
    await discovery.startDiscovery();
    await guardNative(() => alerts.prepare());
  }

  @override
  Future<void> connect(NearbyPhone phone) async {
    final generation = ++_generation;
    await _closeLink(clean: true);
    if (generation != _generation) return;
    _phone = phone;
    _connecting = true;
    _unreachable = false;
    _endedClean = false;
    _inSession = true;
    _sessionId = null;
    _sessionStart = clock.now();
    _watchdog.start();
    _timer.endSession();
    _log.clear();
    _limiter.reset();
    _protocol = ControlProtocol(
      CommandLimiter(clock),
      side: ControlSide.parent,
    );
    _firedBattery = [];
    await guardNativeVoid(
      () => native.startService(role: MonitorRole.parent, title: 'Nunu'),
    );
    if (generation != _generation) return;
    _connectTimeout = clock.once(parentConnectTimeout, () {
      if (generation != _generation || _linkState == LinkState.live) return;
      _unreachable = true;
      _connecting = false;
      unawaited(_closeLink(clean: true));
      _emit();
    });
    try {
      await _openSocket(phone.addresses, phone.port, session: null);
    } catch (_) {
      if (generation != _generation) return;
      _unreachable = true;
      _connecting = false;
      _emit();
      return;
    }
    if (generation != _generation) return;
    _emit();
  }

  @override
  Future<void> setTorch(bool on) async {
    final encoded = _protocol.write(PeerMessage.torch(on: on));
    if (encoded == null) return;
    await _media?.sendChannel(encoded);
  }

  @override
  Future<void> setNight(bool on) async {
    final encoded = _protocol.write(PeerMessage.night(on: on));
    if (encoded == null) return;
    await _media?.sendChannel(encoded);
  }

  @override
  Future<void> stopAlarm() async {
    _watchdog.acknowledge();
    await guardNativeVoid(native.stopSiren);
    _emit();
  }

  @override
  void setAppInFront(bool inFront) {
    _inFront = inFront;
  }

  @override
  Future<void> end() async {
    _generation += 1;
    _connecting = false;
    if (_inSession && !_endedClean) {
      _client?.send(const SessionMessage.bye());
    }
    await _closeLink(clean: true);
    if (_finding) {
      await discovery.stopDiscovery();
      _finding = false;
    }
    await _phonesSub?.cancel();
    _phonesSub = null;
    await guardNativeVoid(native.stopService);
    _inSession = false;
    _snapshot = ParentSessionSnapshot.idle;
    if (!_snapshots.isClosed) _snapshots.add(_snapshot);
  }

  Future<void> _openSocket(
    List<String> hosts,
    int port, {
    required String? session,
  }) async {
    await _clientSub?.cancel();
    await _closedSub?.cancel();
    await _client?.close();
    final client = clientFactory();
    _client = client;
    _clientSub = client.messages.listen((message) {
      unawaited(_onSignal(message));
    });
    _closedSub = client.closed.listen((_) => _onSocketClosed());
    await client.connectAny(hosts: hosts, port: port);
    client.send(
      SessionMessage.hello(v: 1, parentId: _parentId, session: session),
    );
    _link?.setSocketOpen(true);
  }

  Future<void> _onSignal(SessionMessage message) async {
    if (!_inSession) return;
    final generation = _generation;
    if (message is WelcomeMessage) {
      _sessionId = message.session;
      _sessionStart ??= clock.now();
      await _openPeer();
      if (generation != _generation) return;
      return;
    }
    if (message is DeclinedMessage) {
      if (message.reason == 'ended' || message.reason == 'full') {
        _endedClean = message.reason == 'ended';
        await _closeLink(clean: true);
        _inSession = false;
        _emit();
      }
      return;
    }
    if (message is OfferMessage) {
      final link = _link;
      if (link == null) {
        _pendingOffer = message.sdp;
        return;
      }
      await link.handleOffer(message.sdp);
      return;
    }
    if (message is ByeMessage) {
      _endedClean = true;
      await _closeLink(clean: true);
      _inSession = false;
      _watchdog.stop();
      await guardNativeVoid(native.stopSiren);
      _emit();
    }
  }

  Future<void> _openPeer() async {
    await _link?.close();
    await _channelSub?.cancel();
    final media = mediaFactory();
    _media = media;
    final link = PeerLink(
      media: media,
      clock: clock,
      baby: false,
      onAnswer: (sdp) {
        _client?.send(SessionMessage.answer(sdp: sdp));
      },
      onLink: (state) {
        _linkState = state;
        _timer.onLink(state);
        if (state == LinkState.live) {
          _connecting = false;
          _connectTimeout?.cancel();
          _watchdog.setLink(LinkState.live);
          unawaited(_sendSettings());
        } else {
          _watchdog.setLink(state);
        }
        _emit();
      },
      onLive: () {
        unawaited(_sendSettings());
      },
    );
    _link = link;
    _channelSub = media.channelMessages.listen(_onControl);
    await link.start();
    final pending = _pendingOffer;
    _pendingOffer = null;
    if (pending != null) await link.handleOffer(pending);
  }

  void _onControl(String text) {
    final message = _protocol.read(text);
    if (message == null) return;
    if (message is StatusMessage) {
      _battery = message.battery;
      _charging = message.charging;
      _torch = message.torch;
      _nightOn = message.night;
      _nightAuto = message.nightAuto;
      if (message.crying) {
        _crying = true;
        _cryingUntil = clock.uptime() + const Duration(seconds: 10);
      } else if (_cryingUntil != null && clock.uptime() >= _cryingUntil!) {
        _crying = false;
      }
      _watchdog.receiveStatus(
        faultsFromStatus(camera: message.camera, mic: message.mic),
      );
      final battery = evaluateBatteryAlert(
        _firedBattery,
        message.battery,
        message.charging,
      );
      _firedBattery = List<int>.from(battery.fired);
      if (battery.alert != null) {
        unawaited(_alertBattery());
      }
      _emit();
      return;
    }
    if (message is LevelMessage) {
      _level = message.v;
      _log.recordLevel(message.v, clock.now());
      _emit();
      return;
    }
    if (message is EventMessage) {
      final start = _sessionStart ?? clock.now();
      _log.recordEvent(
        id: message.id,
        kind: message.kind,
        atMs: message.at,
        sessionStart: start,
        lengthMs: message.ms,
      );
      if (message.ms == null) {
        unawaited(_alertEvent(message.kind));
      }
      _emit();
      return;
    }
    if (message is EndMessage) {
      _endedClean = true;
      unawaited(_closeLink(clean: true));
      _inSession = false;
      _watchdog.stop();
      unawaited(guardNativeVoid(native.stopSiren));
      _emit();
    }
  }

  Future<void> _sendSettings() async {
    if (_media?.channelOpen != true) return;
    final encoded = _protocol.write(
      PeerMessage.settings(
        cry: settings.cry,
        move: settings.move,
        autoNight: settings.autoNight,
      ),
    );
    if (encoded == null) return;
    await _media?.sendChannel(encoded);
  }

  Future<void> _alertEvent(EventKind kind) async {
    if (!_limiter.allow(kind)) return;
    await guardNativeVoid(() => native.play(NunuSound.chime));
    if (!_inFront) {
      await guardNative(
        () => alerts.notify(switch (kind) {
          EventKind.cry => ParentAlertKind.cry,
          EventKind.move => ParentAlertKind.move,
          EventKind.wake => ParentAlertKind.wake,
        }),
      );
    }
  }

  Future<void> _alertBattery() async {
    await guardNativeVoid(() => native.play(NunuSound.battery));
    if (!_inFront) {
      await guardNative(() => alerts.notify(ParentAlertKind.battery));
    }
  }

  void _onSocketClosed() {
    if (!_inSession || _endedClean) return;
    _link?.setSocketOpen(false);
    _reconnect?.cancel();
    _reconnect = clock.periodic(parentReconnectEvery, () {
      unawaited(_tryReconnect());
    });
    unawaited(_tryReconnect());
  }

  Future<void> _tryReconnect() async {
    if (!_inSession || _endedClean) return;
    if (_client?.isOpen == true) return;
    final phone = _phone;
    if (phone == null) return;
    final hosts = <String>[
      ...phone.addresses,
      for (final found in discovery.current)
        if (found.id == phone.id) ...found.addresses,
    ];
    try {
      await _openSocket(hosts, phone.port, session: _sessionId);
      _reconnect?.cancel();
      _reconnect = null;
    } catch (_) {}
  }

  Future<void> _closeLink({required bool clean}) async {
    _connectTimeout?.cancel();
    _reconnect?.cancel();
    _connectTimeout = null;
    _reconnect = null;
    await _channelSub?.cancel();
    await _clientSub?.cancel();
    await _closedSub?.cancel();
    _channelSub = null;
    _clientSub = null;
    _closedSub = null;
    await _link?.close();
    _link = null;
    _media = null;
    await _client?.close();
    _client = null;
    if (clean) {
      _watchdog.stop();
    }
  }

  void _emit() {
    final cryingHold = _crying &&
        (_cryingUntil == null || clock.uptime() < _cryingUntil!);
    _snapshot = ParentSessionSnapshot(
      link: _linkState,
      connecting: _connecting,
      unreachable: _unreachable,
      endedClean: _endedClean,
      faults: _watchdog.snapshot.faults,
      sirenNeeded: !_endedClean && _watchdog.snapshot.sirenNeeded,
      crying: cryingHold || _crying,
      battery: _battery,
      charging: _charging,
      torch: _torch,
      nightOn: _nightOn,
      nightAuto: _nightAuto,
      level: _level,
      timer: _timer.elapsed,
      events: _log.events,
      minutes: _log.minutes,
      sessionId: _sessionId,
    );
    if (_snapshot.sirenNeeded && !_sirenPlaying) {
      _sirenPlaying = true;
      unawaited(guardNativeVoid(() => native.play(NunuSound.siren)));
      if (!_inFront) {
        unawaited(guardNative(() => alerts.notify(ParentAlertKind.fault)));
      }
    }
    if (!_snapshot.sirenNeeded && _sirenPlaying) {
      _sirenPlaying = false;
      unawaited(guardNativeVoid(native.stopSiren));
    }
    if (!_snapshots.isClosed) _snapshots.add(_snapshot);
  }
}
