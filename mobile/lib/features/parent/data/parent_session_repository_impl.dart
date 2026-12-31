import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../../session/data/session_client.dart';
import '../../session/domain/command_limiter.dart';
import '../../session/domain/control_protocol.dart';
import '../../session/domain/discovery_repository.dart';
import '../../session/domain/link_state.dart';
import '../../session/domain/nearby_phone.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
import '../../session/domain/session_message.dart';
import '../../session/domain/torch_state.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/connection_timer.dart';
import '../domain/night_log.dart';
import '../domain/parent_session_repository.dart';
import 'parent_alarms.dart';
import 'parent_alerts.dart';
import 'parent_connection.dart';

class ParentSessionRepositoryImpl implements ParentSessionRepository {
  ParentSessionRepositoryImpl({
    required this.clock,
    required this.native,
    required this.discovery,
    required this.mediaFactory,
    required this.alerts,
    SessionClientFactory? clientFactory,
    AppSettings? settings,
  }) : settings = settings ?? AppSettings.defaults(),
       connection = ParentConnection(
         clock: clock,
         discovery: discovery,
         mediaFactory: mediaFactory,
         clientFactory: clientFactory ?? SessionClient.new,
       ),
       alarms = ParentAlarms(
         clock: clock,
         native: native,
         alerts: alerts,
         settings: settings,
       ),
       timer = ConnectionTimer(clock),
       log = NightLog(),
       protocol = ControlProtocol(
         CommandLimiter(clock),
         side: ControlSide.parent,
       ) {
    connection.onSignal = (message) {
      unawaited(_onSignal(message));
    };
    connection.onControl = _onControl;
    connection.onLink = _onLink;
    connection.onChannelOpen = () {
      unawaited(applySettings());
    };
    connection.onRemote = () {
      unawaited(connection.media?.setRemoteAudioEnabled(_soundOn));
    };
    connection.onUnreachable = () {
      unawaited(_failConnect(ParentPhase.unreachable, ParentEndReason.lost));
    };
    alarms.onChange = emit;
  }

  final Clock clock;
  final NunuNative native;
  final DiscoveryRepository discovery;
  final PeerMediaFactory mediaFactory;
  final ParentAlerts alerts;
  AppSettings settings;
  final ParentConnection connection;
  final ParentAlarms alarms;
  final ConnectionTimer timer;
  final NightLog log;
  ControlProtocol protocol;
  final _level = ValueNotifier<double>(0);
  final _snapshots = StreamController<ParentSessionSnapshot>.broadcast();
  ParentSessionSnapshot _snapshot = ParentSessionSnapshot.idle;
  DateTime? _sessionStart;
  var _phase = ParentPhase.idle;
  ParentEndReason? _endReason;
  var _finding = false;
  var _sessionGen = 0;
  var _crying = false;
  Duration? _cryingUntil;
  double? _battery;
  var _charging = false;
  var _torch = TorchState.none;
  double? _torchLevel;
  var _nightOn = false;
  var _nightAuto = true;
  var _soundOn = true;
  var _videoPaused = false;

  @override
  Stream<ParentSessionSnapshot> get snapshots => _snapshots.stream;

  @override
  ParentSessionSnapshot get snapshot => _snapshot;

  @override
  ValueListenable<double> get level => _level;

  @override
  Stream<List<NearbyPhone>> get phones => discovery.phones;

  void updateSettings(AppSettings next) {
    settings = next;
    alarms.settings = next;
    unawaited(applySettings());
  }

  @override
  Future<void> startFind() async {
    _finding = true;
    connection.parentId = discovery.newId();
    await discovery.startDiscovery();
    await guardNative(() => alerts.prepare());
  }

  @override
  Future<void> stopFind() async {
    if (!_finding) return;
    await discovery.stopDiscovery();
    _finding = false;
  }

  @override
  Future<void> connect(NearbyPhone phone) async {
    final gen = ++_sessionGen;
    await connection.close();
    if (gen != _sessionGen) return;
    _phase = ParentPhase.connecting;
    _endReason = null;
    _sessionStart = clock.now();
    timer.endSession();
    log.clear();
    protocol = ControlProtocol(CommandLimiter(clock), side: ControlSide.parent);
    _crying = false;
    _cryingUntil = null;
    _battery = null;
    _charging = false;
    _torch = TorchState.none;
    _torchLevel = null;
    _nightOn = false;
    _nightAuto = true;
    _videoPaused = false;
    _level.value = 0;
    alarms.start();
    await guardNativeVoid(
      () => native.startService(role: MonitorRole.parent, title: 'Nunu'),
    );
    if (gen != _sessionGen) return;
    try {
      await connection.connect(phone, id: connection.parentId);
    } catch (_) {
      if (gen != _sessionGen) return;
      await _failConnect(ParentPhase.unreachable, ParentEndReason.lost);
      return;
    }
    if (gen != _sessionGen) return;
    emit();
  }

  Future<void> _failConnect(ParentPhase phase, ParentEndReason reason) async {
    _phase = phase;
    _endReason = reason;
    await connection.close();
    await alarms.close();
    await guardNativeVoid(native.stopService);
    emit();
  }

  @override
  Future<void> setTorch(bool on, [double level = 1]) async {
    await _send(PeerMessage.torch(on: on, level: level));
  }

  @override
  Future<void> setNight(bool on) async {
    await _send(PeerMessage.night(on: on));
  }

  @override
  Future<void> setSound(bool on) async {
    _soundOn = on;
    await connection.media?.setRemoteAudioEnabled(on);
    emit();
  }

  @override
  Future<void> applySettings() async {
    if (connection.media?.channelOpen != true) return;
    await _send(
      PeerMessage.settings(
        cry: settings.cry,
        move: settings.move,
        autoNight: settings.autoNight,
      ),
    );
  }

  Future<void> _send(PeerMessage message) async {
    final encoded = protocol.write(message);
    if (encoded == null) return;
    await connection.media?.sendChannel(encoded);
  }

  @override
  Future<void> stopAlarm() => alarms.stopAlarm();

  @override
  Future<void> attachWindow({
    required String remoteTrackId,
    required bool autoEnter,
    required int width,
    required int height,
  }) async {
    await guardNative(
      () => native.attachPip(
        remoteTrackId: remoteTrackId,
        autoEnter: autoEnter,
        width: width,
        height: height,
      ),
    );
  }

  @override
  Future<void> setWindowRimLost(bool lost) async {
    await guardNativeVoid(
      () => native.setPipRim(lost ? PipRim.lost : PipRim.quiet),
    );
  }

  @override
  void setAppInFront(bool inFront) {
    alarms.inFront = inFront;
  }

  @override
  Future<void> end() async {
    _sessionGen += 1;
    if (_phase == ParentPhase.live || _phase == ParentPhase.connecting) {
      connection.client?.send(const SessionMessage.bye());
    }
    _phase = ParentPhase.ended;
    _endReason = ParentEndReason.user;
    alarms.markClean();
    await connection.close();
    await stopFind();
    await guardNativeVoid(native.stopService);
    await guardNativeVoid(native.detachPip);
    emit();
  }

  Future<void> _onSignal(SessionMessage message) async {
    if (_phase != ParentPhase.connecting && _phase != ParentPhase.live) return;
    if (message is WelcomeMessage) {
      connection.sessionId = message.session;
      _sessionStart ??= clock.now();
      return;
    }
    if (message is DeclinedMessage) {
      if (connection.everLive) {
        alarms.markLostSession();
        _phase = ParentPhase.ended;
        _endReason = ParentEndReason.lost;
        await connection.close();
        emit();
        return;
      }
      final reason = switch (message.reason) {
        'full' => ParentEndReason.full,
        'version' => ParentEndReason.version,
        _ => ParentEndReason.lost,
      };
      await _failConnect(ParentPhase.ended, reason);
      return;
    }
    if (message is OfferMessage) {
      await connection.handleOffer(message.sdp, restart: message.restart);
      return;
    }
    if (message is ByeMessage) {
      await _babyEnded();
    }
  }

  void _onLink(LinkState state) {
    timer.onLink(state);
    alarms.setLink(state);
    if (state == LinkState.live) _phase = ParentPhase.live;
    emit();
  }

  void _onControl(String text) {
    final message = protocol.read(text);
    if (message == null) return;
    if (message is StatusMessage) {
      _battery = message.battery;
      _charging = message.charging;
      _torch = message.torch;
      _torchLevel = message.torchLevel;
      _nightOn = message.night;
      _nightAuto = message.nightAuto;
      _videoPaused = message.paused;
      if (message.crying) {
        if (!_crying) {
          _cryingUntil = clock.uptime() + const Duration(seconds: 10);
        }
        _crying = true;
      } else if (_cryingUntil == null || clock.uptime() >= _cryingUntil!) {
        _crying = false;
      }
      alarms.receiveStatus(
        camera: message.paused || message.camera,
        mic: message.mic,
      );
      unawaited(alarms.onBattery(message.battery, message.charging));
      emit();
      return;
    }
    if (message is LevelMessage) {
      _level.value = message.v;
      log.recordLevel(message.v, clock.now());
      return;
    }
    if (message is EventMessage) {
      final start = _sessionStart ?? clock.now();
      if (message.ms != null) {
        log.patchEventEnd(message.id, message.ms!);
      } else {
        log.recordEvent(
          id: message.id,
          kind: message.kind,
          atMs: message.at,
          sessionStart: start,
        );
        unawaited(alarms.onEvent(message.kind));
      }
      emit();
      return;
    }
    if (message is EndMessage) {
      unawaited(_babyEnded());
    }
  }

  Future<void> _babyEnded() async {
    if (_phase == ParentPhase.ended) return;
    _phase = ParentPhase.ended;
    _endReason = ParentEndReason.babyEnd;
    alarms.markClean();
    await connection.close();
    await guardNativeVoid(native.stopService);
    await guardNativeVoid(native.detachPip);
    emit();
  }

  void emit() {
    final cryingHold =
        _crying || (_cryingUntil != null && clock.uptime() < _cryingUntil!);
    _snapshot = ParentSessionSnapshot(
      phase: _phase,
      link: connection.linkState,
      endReason: _endReason,
      faults: alarms.watchdog.snapshot.faults,
      sirenNeeded: !alarms.cleanEnd && alarms.watchdog.snapshot.sirenNeeded,
      crying: cryingHold,
      battery: _battery,
      charging: _charging,
      torch: _torch,
      nightOn: _nightOn,
      nightAuto: _nightAuto,
      soundOn: _soundOn,
      timer: timer.elapsed,
      events: log.events,
      minutes: log.minutes,
      sessionId: connection.sessionId,
      remoteStream: connection.media?.remoteStream,
      videoPaused: _videoPaused,
      torchLevel: _torchLevel,
    );
    if (!_snapshots.isClosed) _snapshots.add(_snapshot);
  }
}
