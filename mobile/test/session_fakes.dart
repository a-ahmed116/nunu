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
  var sirenStops = 0;
  var throwOnPlay = false;

  @override
  Stream<NativeEvent> get events => _events.stream;

  void emit(NativeEvent event) => _events.add(event);

  @override
  Future<bool> isPipSupported() async => false;

  @override
  Future<bool> attachPip({
    required String remoteTrackId,
    required bool autoEnter,
    required int width,
    required int height,
  }) async =>
      false;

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
  Future<void> startAnalysis({
    required String videoTrackId,
    required String audioTrackId,
  }) async {
    throw UnimplementedError('analysis');
  }

  @override
  Future<void> moveAnalysisToVideoTrack(String videoTrackId) async {
    throw UnimplementedError('analysis');
  }

  @override
  Future<void> stopAnalysis() async {}

  @override
  Future<void> setNightProcessing(bool enabled) async {
    throw UnimplementedError('night');
  }

  @override
  Future<bool> setNightExposure(bool enabled) async => false;

  @override
  Future<void> play(NunuSound sound) async {
    if (throwOnPlay) throw StateError('native');
    plays.add(sound);
  }

  @override
  Future<void> stopSiren() async {
    sirenStops += 1;
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {}

  @override
  Future<void> setScreenBrightness(double? value) async {}

  @override
  Future<void> watchBattery(bool enabled) async {}

  @override
  Future<void> openAppSettings() async {}

  Future<void> close() => _events.close();
}

class FakeCapture implements BabyCapture {
  CapturedMedia? _current;
  var torch = false;
  var opens = 0;

  @override
  CapturedMedia? get current => _current;

  @override
  Future<CapturedMedia> open({int fps = 24}) async {
    opens += 1;
    _current = const CapturedMedia(
      stream: 'stream',
      videoTrackId: 'video',
      audioTrackId: 'audio',
      videoTrack: 'track',
    );
    return _current!;
  }

  @override
  Future<bool> hasTorch() async => true;

  @override
  Future<bool> setTorch(bool on) async {
    torch = on;
    return true;
  }

  @override
  Future<void> close() async {
    _current = null;
    torch = false;
  }
}

class FakeDiscovery implements DiscoveryRepository {
  FakeDiscovery({this.addresses = const ['127.0.0.1']});

  final List<String> addresses;
  final _phones = StreamController<List<NearbyPhone>>.broadcast();
  final _faults = StreamController<DiscoveryFault?>.broadcast();
  var _id = 0;

  @override
  Stream<List<NearbyPhone>> get phones => _phones.stream;

  @override
  Stream<DiscoveryFault?> get faults => _faults.stream;

  @override
  List<NearbyPhone> current = const [];

  @override
  DiscoveryFault? fault;

  @override
  Future<String> deviceName() async => 'TestPhone';

  @override
  String newId() {
    _id += 1;
    return 'id${_id.toString().padLeft(14, '0')}xxxx';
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
  }) async {}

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
  }) =>
      'nunu://join?v=1&id=$id&a=${addresses.join(',')}&p=$port&n=$name';

  @override
  Future<void> dispose() async {
    await _phones.close();
    await _faults.close();
  }
}

class FakeAlerts implements ParentAlerts {
  final notices = <ParentAlertKind>[];

  @override
  Future<void> prepare() async {}

  @override
  Future<void> notify(ParentAlertKind kind) async {
    notices.add(kind);
  }
}

class LinkedMedia implements PeerMedia {
  LinkedMedia();

  LinkedMedia? peer;
  final _ice = StreamController<PeerIce>.broadcast();
  final _gathering = StreamController<void>.broadcast();
  final _channel = StreamController<String>.broadcast();
  var _gatheringDone = false;
  var _channelOpen = false;
  var _closed = false;
  String _sdp = 'v=0';
  final sent = <String>[];

  @override
  Stream<PeerIce> get ice => _ice.stream;

  @override
  Stream<void> get gathering => _gathering.stream;

  @override
  bool get gatheringDone => _gatheringDone;

  @override
  bool get channelOpen => _channelOpen;

  @override
  Stream<String> get channelMessages => _channel.stream;

  void goLive() {
    if (_closed) return;
    _channelOpen = true;
    _ice.add(PeerIce.connected);
  }

  void failIce() {
    if (_closed) return;
    _channelOpen = false;
    _ice.add(PeerIce.failed);
  }

  @override
  Future<void> openBaby() async {}

  @override
  Future<void> openParent() async {}

  @override
  Future<void> makeOffer({required bool restart}) async {
    _gatheringDone = false;
    _sdp = restart ? 'v=0 restart host' : 'v=0 offer host';
    completeGathering();
  }

  @override
  Future<void> acceptOffer(String sdp) async {}

  @override
  Future<void> makeAnswer() async {
    _gatheringDone = false;
    _sdp = 'v=0 answer host';
    completeGathering();
  }

  @override
  Future<void> acceptAnswer(String sdp) async {
    goLive();
    peer?.goLive();
  }

  @override
  Future<String?> readLocalSdp() async => _sdp;

  @override
  Future<void> applySenderLimits() async {}

  @override
  Future<void> sendChannel(String text) async {
    sent.add(text);
    final other = peer;
    if (other == null || other._closed || !_channelOpen) return;
    other._channel.add(text);
  }

  @override
  Future<void> replaceVideoTrack(Object track, Object stream) async {}

  void completeGathering() {
    _gatheringDone = true;
    if (!_gathering.isClosed) _gathering.add(null);
  }

  @override
  Future<void> close() async {
    _closed = true;
    _channelOpen = false;
    if (!_ice.isClosed) await _ice.close();
    if (!_gathering.isClosed) await _gathering.close();
    if (!_channel.isClosed) await _channel.close();
  }
}

class MediaPairing {
  final babies = <LinkedMedia>[];
  final parents = <LinkedMedia>[];

  LinkedMedia baby() {
    final media = LinkedMedia();
    babies.add(media);
    return media;
  }

  LinkedMedia parent() {
    final media = LinkedMedia();
    parents.add(media);
    if (babies.length >= parents.length) {
      final baby = babies[parents.length - 1];
      baby.peer = media;
      media.peer = baby;
    }
    return media;
  }
}
