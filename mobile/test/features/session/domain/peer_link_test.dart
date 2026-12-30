import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/peer_link.dart';
import 'package:nunu/features/session/domain/peer_media.dart';

import '../../../fake_clock.dart';

void main() {
  late FakeClock clock;
  late FakePeerMedia media;
  late PeerLink link;
  late List<LinkState> states;
  late List<bool> offers;
  var liveCount = 0;

  Future<void> startBaby() async {
    clock = FakeClock();
    media = FakePeerMedia();
    states = [];
    offers = [];
    liveCount = 0;
    link = PeerLink(
      media: media,
      clock: clock,
      baby: true,
      onOffer: (_, restart) => offers.add(restart),
      onLive: () => liveCount += 1,
      onLink: states.add,
    );
    final started = link.start();
    await pumpEventQueue();
    media.completeGathering();
    await started;
  }

  test('gather timeout is 3 s', () async {
    clock = FakeClock();
    media = FakePeerMedia();
    offers = [];
    link = PeerLink(
      media: media,
      clock: clock,
      baby: true,
      onOffer: (_, restart) => offers.add(restart),
    );
    final started = link.start();
    await pumpEventQueue();
    clock.elapse(const Duration(seconds: 2));
    expect(offers, isEmpty);
    clock.elapse(const Duration(seconds: 1));
    await started;
    expect(offers, [false]);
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
    offers.clear();
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offers, [true]);
    clock.elapse(const Duration(seconds: 5));
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offers, [true, true]);
  });

  test('first connect timeout is 15 s', () async {
    await startBaby();
    clock.elapse(const Duration(seconds: 14));
    expect(link.state, LinkState.connecting);
    clock.elapse(const Duration(seconds: 1));
    expect(link.state, LinkState.lost);
  });

  test('a new socket restarts only when the link is not live', () async {
    await startBaby();
    media.setIce(PeerIce.connected);
    await pumpEventQueue();
    offers.clear();
    link.setSocketOpen(false);
    link.setSocketOpen(true);
    expect(offers, isEmpty);
    media.setIce(PeerIce.failed);
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    offers.clear();
    link.setSocketOpen(false);
    link.setSocketOpen(true);
    await pumpEventQueue();
    media.completeGathering();
    await pumpEventQueue();
    expect(offers, [true]);
  });
}

class FakePeerMedia implements PeerMedia {
  final _ice = StreamController<PeerIce>.broadcast();
  final _gathering = StreamController<void>.broadcast();
  bool _gatheringDone = false;
  String? _sdp = 'v=0';

  @override
  Stream<PeerIce> get ice => _ice.stream;

  @override
  Stream<void> get gathering => _gathering.stream;

  @override
  bool get gatheringDone => _gatheringDone;

  @override
  String? get localSdp => _sdp;

  void setIce(PeerIce value) => _ice.add(value);

  void completeGathering() {
    _gatheringDone = true;
    _gathering.add(null);
  }

  @override
  Future<void> openBaby() async {}

  @override
  Future<void> openParent() async {}

  @override
  Future<void> makeOffer({required bool restart}) async {
    _gatheringDone = false;
    _sdp = restart ? 'v=0 restart' : 'v=0';
  }

  @override
  Future<void> acceptOffer(String sdp) async {}

  @override
  Future<void> makeAnswer() async {
    _gatheringDone = false;
  }

  @override
  Future<void> acceptAnswer(String sdp) async {}

  @override
  Future<void> applySenderLimits() async {}

  @override
  Future<void> close() async {
    await _ice.close();
    await _gathering.close();
  }
}
