import 'dart:async';

import 'package:nunu/features/baby/data/baby_capture.dart';
import 'package:nunu/features/parent/data/parent_alerts.dart';
import 'package:nunu/features/session/domain/discovery_fault.dart';
import 'package:nunu/features/session/domain/discovery_repository.dart';
import 'package:nunu/features/session/domain/join_target.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/peer_media.dart';
import 'package:nunu_native/nunu_native.dart';

class FakeNative implements NunuNative {
  final _events = StreamController<NativeEvent>.broadcast();
  final plays = <NunuSound>[];

  @override
  Stream<NativeEvent> get events => _events.stream;

  void emit(NativeEvent event) {
    _events.add(event);
  }

  @override
  Future<bool> isPipSupported() async => false;

  @override
  Future<bool> attachPip({
    required String remoteTrackId,
    required bool autoEnter,
  }) async => false;

  @override
  Future<void> setPipAutoEnter(bool enabled) async {}

  @override
  Future<void> setPipRim(PipRim rim) async {}

  @override
  Future<void> detachPip() async {}

  @override
  Future<void> startService({
    required MonitorRole role,
    required String title,
  }) async {}

  @override
  Future<void> stopService() async {}

  @override
  Future<void> stopAnalysis() async {}

  final nightProcessing = <bool>[];

  @override
  Future<void> setNightProcessing(bool enabled) async {
    nightProcessing.add(enabled);
  }

  final exposures = <bool>[];
  var exposureOk = false;
  var analysisStarts = 0;
  final analysisAudio = <String>[];
  void Function()? onExposure;
  Completer<void>? holdExposure;

  @override
  Future<void> startAnalysis({
    required String videoTrackId,
    required String audioTrackId,
  }) async {
    analysisStarts += 1;
    analysisAudio.add(audioTrackId);
  }

  @override
  Future<bool> setNightExposure(bool enabled) async {
    exposures.add(enabled);
    onExposure?.call();
    final hold = holdExposure;
    if (hold != null) await hold.future;
    return exposureOk;
  }

  @override
  Future<void> play(NunuSound sound) async {
    plays.add(sound);
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {}

  final brightness = <double?>[];

  @override
  Future<void> setScreenBrightness(double? value) async {
    brightness.add(value);
  }

  var torchAdjustable = true;
  var torchOk = true;
  Duration torchDelay = Duration.zero;
  final torchLevels = <double>[];

  @override
  Future<bool> isTorchAdjustable() async => torchAdjustable;

  @override
  Future<bool> setTorchLevel(double level) async {
    if (torchDelay > Duration.zero) {
      await Future<void>.delayed(torchDelay);
    }
    torchLevels.add(level);
    return torchOk;
  }

  @override
  Future<void> watchBattery(bool enabled) async {}

  @override
  Future<void> openAppSettings() async {}

  @override
  Future<bool> isLocalNetworkDenied() async => false;

  Future<void> close() => _events.close();
}

class FakeCapture implements BabyCapture {
  FakeCapture({this.openDelay = Duration.zero});

  final Duration openDelay;
  CapturedMedia? _current;
  var listens = 0;
  final stops = <bool>[];
  var listening = false;

  var torch = false;
  var torchLevel = 0.0;
  final torchLevels = <double>[];
  var opens = 0;
  var closes = 0;
  var failOpens = 0;
  Completer<void>? holdClose;
  CaptureTrack? audioTrack;
  CaptureTrack? videoTrack;

  @override
  CapturedMedia? get current => _current;

  @override
  Object? get preview => _preview;

  Object? _preview;
  Completer<void>? holdMic;
  var pictures = 0;
  var audioWakes = 0;

  @override
  void notePicture() {
    pictures += 1;
  }

  @override
  void wakeAudio() {
    audioWakes += 1;
  }

  Future<void> _delay() async {
    if (openDelay > Duration.zero) {
      await Future<void>.delayed(openDelay);
    }
  }

  @override
  Future<CapturedMedia> open({
    required bool microphone,
    void Function()? onCamera,
    bool Function()? stillWanted,
  }) async {
    opens += 1;
    await _delay();
    if (failOpens > 0) {
      failOpens -= 1;
      throw StateError('camera');
    }
    videoTrack = CaptureTrack('video-$opens');
    _preview = 'preview-$opens';
    onCamera?.call();
    final hold = holdMic;
    if (hold != null) await hold.future;
    audioTrack = microphone ? CaptureTrack('audio-$opens') : null;
    _current = CapturedMedia(
      stream: 'stream-$opens',
      videoTrackId: videoTrack!.id,
      audioTrackId: audioTrack?.id,
      videoTrack: videoTrack,
      audioTrack: audioTrack,
    );
    return _current!;
  }

  @override
  Future<void> listen() async {
    listens += 1;
    listening = true;
  }

  @override
  Future<void> stopListening({required bool keepRecording}) async {
    if (!listening) return;
    listening = false;
    stops.add(keepRecording);
  }

  var torchPresent = true;
  var torchOk = true;

  @override
  Future<bool> hasTorch() async => torchPresent;

  @override
  Future<bool> setTorch(bool on, {double level = 1}) async {
    torch = on && torchOk;
    torchLevel = torch ? level : 0;
    torchLevels.add(torchLevel);
    return torchOk;
  }

  @override
  Future<void> setVideoEnabled(bool enabled) async {
    videoTrack?.enabled = enabled;
  }

  @override
  Future<void> close() async {
    closes += 1;
    final hold = holdClose;
    if (hold != null) await hold.future;
    audioTrack?.stopped = true;
    videoTrack?.stopped = true;
    _current = null;
    _preview = null;
    torch = false;
  }
}

class FakeDiscovery implements DiscoveryRepository {
  FakeDiscovery({this.addresses = const ['127.0.0.1']});

  static var _nextId = 0;
  final List<String> addresses;
  final _phones = StreamController<List<NearbyPhone>>.broadcast();
  final _faults = StreamController<DiscoveryFault?>.broadcast();

  @override
  Stream<List<NearbyPhone>> get phones => _phones.stream;

  @override
  Stream<DiscoveryFault?> get faults => _faults.stream;

  @override
  List<NearbyPhone> current = const [];

  @override
  DiscoveryFault? fault;

  bool? busy;
  var broadcasts = 0;

  @override
  Future<String> deviceName() async => 'TestPhone';

  @override
  String newId() {
    _nextId += 1;
    return 'id${_nextId.toString().padLeft(14, '0')}xxxx';
  }

  @override
  Future<void> startDiscovery() async {}

  @override
  Future<void> stopDiscovery() async {}

  @override
  Future<void> startBroadcast({
    required String id,
    required String name,
    required int port,
    required bool busy,
  }) async {
    this.busy = busy;
    broadcasts += 1;
  }

  @override
  Future<void> stopBroadcast() async {}

  @override
  Future<List<String>> localAddresses() async => addresses;

  @override
  JoinTarget? parseQr(String raw) => null;

  @override
  String buildQr({
    required String id,
    required List<String> addresses,
    required int port,
    required String name,
  }) => 'nunu://join?v=1&id=$id&a=${addresses.join(',')}&p=$port&n=$name';

  @override
  Future<void> dispose() async {
    await _phones.close();
    await _faults.close();
  }
}

class FakeAlerts implements ParentAlerts {
  final notices = <String>[];

  @override
  Future<void> prepare() async {}

  @override
  Future<void> notify(ParentAlertKind kind, String body) async {
    notices.add(body);
  }
}

class LinkedMedia implements PeerMedia {
  LinkedMedia({this.openDelay = Duration.zero});

  final Duration openDelay;

  LinkedMedia? peer;
  final _ice = StreamController<PeerIce>.broadcast();
  final _channel = StreamController<String>.broadcast();
  final _open = StreamController<bool>.broadcast();
  var _channelOpen = false;
  var _closed = false;
  String _sdp = 'v=0';
  var muteRemote = false;
  var hadOffer = false;
  var closed = false;
  var holdLive = false;
  var pendingLive = false;
  Object? localStream;

  @override
  Stream<PeerIce> get ice => _ice.stream;

  @override
  bool get channelOpen => _channelOpen;

  @override
  Stream<bool> get channelOpenChanges => _open.stream;

  @override
  Stream<String> get channelMessages => _channel.stream;

  @override
  Object? get remoteStream => 'remote';

  @override
  Stream<Object?> get remoteStreamChanges => const Stream.empty();

  void goLive() {
    if (_closed) return;
    _channelOpen = true;
    if (!_open.isClosed) _open.add(true);
    _ice.add(PeerIce.connected);
  }

  void failIce() {
    if (_closed) return;
    _channelOpen = false;
    _ice.add(PeerIce.failed);
  }

  void closeChannel() {
    if (_closed) return;
    _channelOpen = false;
    if (!_open.isClosed) _open.add(false);
  }

  @override
  Future<void> openBaby() async {}

  @override
  Future<void> openParent() async {
    if (openDelay > Duration.zero) {
      await Future<void>.delayed(openDelay);
    }
  }

  @override
  Future<String?> makeOffer({required bool restart}) async {
    _sdp = restart ? 'v=0 restart host' : 'v=0 offer host';
    return _sdp;
  }

  @override
  Future<void> acceptOffer(String sdp) async {
    final restart = sdp.contains('restart');
    if (hadOffer && !restart) {
      throw StateError('offer');
    }
    hadOffer = true;
  }

  @override
  Future<String?> makeAnswer() async {
    _sdp = 'v=0 answer host';
    return _sdp;
  }

  @override
  Future<void> acceptAnswer(String sdp) async {
    if (holdLive) {
      pendingLive = true;
      return;
    }
    goLive();
    peer?.goLive();
  }

  void releaseLive() {
    holdLive = false;
    if (!pendingLive) return;
    pendingLive = false;
    goLive();
    peer?.goLive();
  }

  @override
  Future<void> applySenderLimits() async {}

  @override
  Future<void> sendChannel(String text) async {
    final other = peer;
    if (other == null || other._closed || !_channelOpen) return;
    other._channel.add(text);
  }

  @override
  Future<void> setRemoteAudioEnabled(bool enabled) async {
    muteRemote = !enabled;
  }

  @override
  Future<void> close() async {
    _closed = true;
    closed = true;
    _channelOpen = false;
    if (!_ice.isClosed) await _ice.close();
    if (!_channel.isClosed) await _channel.close();
    if (!_open.isClosed) await _open.close();
  }
}

class MediaPairing {
  MediaPairing({this.parentOpenDelay = Duration.zero});

  final Duration parentOpenDelay;
  final babies = <LinkedMedia>[];
  final parents = <LinkedMedia>[];

  var holdLive = false;

  LinkedMedia baby({Object? localStream}) {
    final media = LinkedMedia()
      ..localStream = localStream
      ..holdLive = holdLive;
    babies.add(media);
    _pair();
    return media;
  }

  void releaseLive() {
    holdLive = false;
    for (final media in babies) {
      media.releaseLive();
    }
  }

  LinkedMedia parent() {
    final media = LinkedMedia(openDelay: parentOpenDelay);
    parents.add(media);
    _pair();
    return media;
  }

  void _pair() {
    final count = babies.length < parents.length
        ? babies.length
        : parents.length;
    for (var i = 0; i < count; i++) {
      babies[i].peer = parents[i];
      parents[i].peer = babies[i];
    }
  }
}
