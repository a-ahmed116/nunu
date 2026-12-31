import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/data/parent_connection.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/peer_media.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

void main() {
  late FakeClock clock;
  late ParentConnection connection;
  late int unreachable;

  Future<void> start() async {
    clock = FakeClock();
    unreachable = 0;
    connection = ParentConnection(
      clock: clock,
      discovery: FakeDiscovery(),
      mediaFactory: ({localStream}) => _Media(),
      clientFactory: _Client.new,
    );
    connection.onUnreachable = () => unreachable += 1;
    await connection.connect(
      const NearbyPhone(
        id: 'baby',
        name: 'baby',
        busy: false,
        addresses: ['127.0.0.1'],
        port: 9,
      ),
      id: 'parent',
    );
  }

  tearDown(() async {
    await connection.close();
  });

  test('no offer is unreachable at 15 s', () async {
    await start();
    clock.elapse(const Duration(seconds: 14));
    expect(unreachable, 0);
    expect(connection.linkState, LinkState.connecting);
    clock.elapse(const Duration(seconds: 1));
    expect(unreachable, 1);
  });

  test('an offer at 14 s stays connecting at 16 s and ends at 29 s once', () async {
    await start();
    clock.elapse(const Duration(seconds: 14));
    await connection.handleOffer('v=0', restart: false);
    clock.elapse(const Duration(seconds: 2));
    expect(unreachable, 0);
    expect(connection.linkState, LinkState.connecting);
    clock.elapse(const Duration(seconds: 13));
    expect(unreachable, 1);
    clock.elapse(const Duration(seconds: 5));
    expect(unreachable, 1);
  });

  test('a second offer does not move the end', () async {
    await start();
    clock.elapse(const Duration(seconds: 14));
    await connection.handleOffer('v=0 first', restart: false);
    clock.elapse(const Duration(seconds: 6));
    await connection.handleOffer('v=0 second', restart: false);
    clock.elapse(const Duration(seconds: 8));
    expect(unreachable, 0);
    clock.elapse(const Duration(seconds: 1));
    expect(unreachable, 1);
    clock.elapse(const Duration(seconds: 10));
    expect(unreachable, 1);
  });
}

class _Client extends SessionClient {
  @override
  Future<void> connectAny({
    required List<String> hosts,
    required int port,
    Duration timeout = const Duration(seconds: 3),
  }) async {}
}

class _Media implements PeerMedia {
  final _ice = StreamController<PeerIce>.broadcast();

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

  @override
  Future<void> openBaby() async {}

  @override
  Future<void> openParent() async {}

  @override
  Future<String?> makeOffer({required bool restart}) async => 'v=0';

  @override
  Future<void> acceptOffer(String sdp) async {}

  @override
  Future<String?> makeAnswer() async => 'v=0 answer';

  @override
  Future<void> acceptAnswer(String sdp) async {}

  @override
  Future<void> applySenderLimits() async {}

  @override
  Future<void> sendChannel(String text) async {}

  @override
  Future<void> setRemoteAudioEnabled(bool enabled) async {}

  @override
  Future<void> close() async {
    if (!_ice.isClosed) await _ice.close();
  }
}
