import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/peer_link.dart';
import 'package:nunu/features/session/domain/peer_media.dart';
import 'package:nunu/features/session/domain/sdp_hosts.dart';

import '../../../fake_clock.dart';

void main() {
  late FakeClock clock;
  late FakePeerMedia media;
  late PeerLink link;
  late List<String> sentOffers;
  late List<bool> offerRestarts;
  var liveCount = 0;

  Future<void> startBaby({bool gather = true}) async {
    clock = FakeClock();
    media = FakePeerMedia(clock);
    sentOffers = [];
    offerRestarts = [];
    liveCount = 0;
    link = PeerLink(
      media: media,
      clock: clock,
      baby: true,
      onOffer: (sdp, restart) {
        sentOffers.add(sdp);
        offerRestarts.add(restart);
      },
      onLive: () => liveCount += 1,
    );
    final started = link.start();
    await pumpEventQueue();
    if (gather) {
      media.completeGathering();
      await started;
    } else {
      clock.elapse(peerGatherTimeout);
      await started;
    }
  }

  test('gather timeout is 3 s', () async {
    clock = FakeClock();
    media = FakePeerMedia(clock);
    sentOffers = [];
    link = PeerLink(
      media: media,
      clock: clock,
      baby: true,
      onOffer: (sdp, _) => sentOffers.add(sdp),
    );
    final started = link.start();
    await pumpEventQueue();
    clock.elapse(const Duration(seconds: 2));
    expect(sentOffers, isEmpty);
    clock.elapse(const Duration(seconds: 1));
    await started;
    expect(sentOffers, hasLength(1));
  });

  test('the sent SDP includes host candidates after gathering', () async {
    await startBaby();
    expect(sentOffers, hasLength(1));
    expect(candidateTypesIn(sentOffers.single), {'host'});
    expect(sentOffers.single.contains('a=candidate:'), isTrue);
  });

  test('ICE disconnected stays live for 2 s then reconnects', () async {
    await startBaby();
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    expect(link.state, LinkState.live);
    media.setIce(PeerIce.disconnected);
    await pumpEventQueue();
    clock.elapse(const Duration(seconds: 1));
    expect(link.state, LinkState.live);
    clock.elapse(const Duration(seconds: 1));
    expect(link.state, LinkState.reconnecting);
  });

  test('ICE failed goes reconnecting at once', () async {
    await startBaby();
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    expect(link.state, LinkState.reconnecting);
  });

  test('lost 10 s after leaving live, then live again', () async {
    await startBaby();
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    clock.elapse(const Duration(seconds: 9));
    expect(link.state, LinkState.reconnecting);
    clock.elapse(const Duration(seconds: 1));
    expect(link.state, LinkState.lost);
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    expect(link.state, LinkState.live);
    expect(liveCount, 1);
  });

  test('restart offers every 5 s while not live', () async {
    await startBaby();
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    sentOffers.clear();
    offerRestarts.clear();
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offerRestarts, [true]);
    clock.elapse(const Duration(seconds: 5));
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offerRestarts, [true, true]);
  });

  test('ICE failure with a closed socket still starts the 5 s restart timer',
      () async {
    await startBaby();
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    link.setSocketOpen(false);
    sentOffers.clear();
    offerRestarts.clear();
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    expect(offerRestarts, isEmpty);
    link.setSocketOpen(true);
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offerRestarts, [true]);
    for (var i = 0; i < 6; i++) {
      clock.elapse(const Duration(seconds: 5));
      await pumpEventQueue();
      media.completeGathering();
      await pumpEventQueue();
    }
    expect(offerRestarts.length, 7);
  });

  test('first connect timeout is 15 s even while gathering', () async {
    clock = FakeClock();
    media = FakePeerMedia(clock);
    link = PeerLink(media: media, clock: clock, baby: true);
    final started = link.start();
    await pumpEventQueue();
    clock.elapse(const Duration(seconds: 14));
    expect(link.state, LinkState.connecting);
    clock.elapse(const Duration(seconds: 1));
    expect(link.state, LinkState.lost);
    media.completeGathering();
    await started;
  });

  test('close during start does not leave the first-connect timer', () async {
    clock = FakeClock();
    media = FakePeerMedia(clock);
    link = PeerLink(media: media, clock: clock, baby: true);
    final started = link.start();
    await pumpEventQueue();
    await link.close();
    clock.elapse(const Duration(seconds: 15));
    expect(link.state, isNot(LinkState.lost));
    await started;
  });

  test('a new socket restarts only when the link is not live', () async {
    await startBaby();
    await link.handleAnswer('v=0 answer');
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    offerRestarts.clear();
    link.setSocketOpen(false);
    link.setSocketOpen(true);
    expect(offerRestarts, isEmpty);
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    await link.handleAnswer('v=0 restart-answer');
    offerRestarts.clear();
    link.setSocketOpen(false);
    link.setSocketOpen(true);
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offerRestarts, [true]);
  });

  test('two parent offers in a row both finish gathering', () async {
    clock = FakeClock();
    media = FakePeerMedia(clock);
    final answers = <String>[];
    link = PeerLink(
      media: media,
      clock: clock,
      baby: false,
      onAnswer: answers.add,
    );
    await link.start();
    final first = link.handleOffer('v=0 first');
    await pumpEventQueue();
    final second = link.handleOffer('v=0 second');
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    media.completeGathering();
    await first;
    await second;
    expect(answers, isNotEmpty);
    expect(answers.last.contains('a=candidate:'), isTrue);
  });

  test('an answer is ignored unless an offer is open, and a young offer stays',
      () async {
    clock = FakeClock();
    media = FakePeerMedia(clock);
    link = PeerLink(media: media, clock: clock, baby: true);
    await link.handleAnswer('v=0 answer');
    expect(media.acceptedAnswers, isEmpty);

    await startBaby();
    expect(media.acceptedAnswers, isEmpty);
    await link.handleAnswer('v=0 first');
    expect(media.acceptedAnswers, ['v=0 first']);

    await startBaby();
    offerRestarts.clear();
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    expect(offerRestarts, isEmpty);
    clock.elapse(const Duration(seconds: 5));
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offerRestarts, [true]);
  });
}

class FakePeerMedia implements PeerMedia {
  FakePeerMedia(this.clock);

  final FakeClock clock;
  final _ice = StreamController<PeerIce>.broadcast();
  String _sdp = 'v=0';
  Completer<String?>? _gather;
  Timer? _gatherTimer;
  final List<String> acceptedAnswers = [];

  @override
  Stream<PeerIce> get ice => _ice.stream;

  @override
  bool get channelOpen => false;

  @override
  Stream<bool> get channelOpenChanges => const Stream.empty();

  @override
  Stream<String> get channelMessages => const Stream.empty();

  @override
  Object? get remoteStream => null;

  @override
  Stream<Object?> get remoteStreamChanges => const Stream.empty();

  void setIce(PeerIce value) => _ice.add(value);

  void completeGathering() {
    _sdp =
        'v=0\r\na=candidate:1 1 UDP 2122260223 192.168.1.20 54321 typ host\r\n';
    _finishGather();
  }

  Future<String?> _waitGathered() {
    final wait = Completer<String?>();
    _gather = wait;
    _gatherTimer?.cancel();
    _gatherTimer = clock.once(peerGatherTimeout, _finishGather);
    return wait.future;
  }

  void _finishGather() {
    _gatherTimer?.cancel();
    _gatherTimer = null;
    final wait = _gather;
    _gather = null;
    if (wait != null && !wait.isCompleted) wait.complete(_sdp);
  }

  @override
  Future<void> openBaby() async {}

  @override
  Future<void> openParent() async {}

  @override
  Future<String?> makeOffer({required bool restart}) {
    _sdp = restart ? 'v=0 restart' : 'v=0';
    return _waitGathered();
  }

  @override
  Future<void> acceptOffer(String sdp) async {}

  @override
  Future<String?> makeAnswer() {
    _sdp = 'v=0 answer';
    return _waitGathered();
  }

  @override
  Future<void> acceptAnswer(String sdp) async {
    acceptedAnswers.add(sdp);
  }

  @override
  Future<void> applySenderLimits() async {}

  @override
  Future<void> sendChannel(String text) async {}

  @override
  Future<void> replaceVideoTrack(Object track, Object stream) async {}

  @override
  Future<void> setRemoteAudioEnabled(bool enabled) async {}

  @override
  Future<void> close() async {
    _finishGather();
    if (!_ice.isClosed) await _ice.close();
  }
}
