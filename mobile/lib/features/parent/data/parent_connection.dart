import 'dart:async';

import '../../../core/time/clock.dart';
import '../../session/data/session_client.dart';
import '../../session/domain/link_state.dart';
import '../../session/domain/nearby_phone.dart';
import '../../session/domain/peer_link.dart';
import '../../session/domain/peer_media.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/session_message.dart';
import '../../session/domain/discovery_repository.dart';

const Duration parentReconnectEvery = Duration(seconds: 2);
const Duration parentConnectTimeout = Duration(seconds: 15);

typedef SessionClientFactory = SessionClient Function();

class ParentConnection {
  ParentConnection({
    required this.clock,
    required this.discovery,
    required this.mediaFactory,
    required this.clientFactory,
  });

  final Clock clock;
  final DiscoveryRepository discovery;
  final PeerMediaFactory mediaFactory;
  final SessionClientFactory clientFactory;

  SessionClient? client;
  PeerMedia? media;
  String? sessionId;
  String parentId = '';
  LinkState linkState = LinkState.connecting;
  var everLive = false;
  bool get linkLive => linkState == LinkState.live;
  void Function()? onRemote;
  void Function(SessionMessage message)? onSignal;
  void Function(String text)? onControl;
  void Function(LinkState state)? onLink;
  void Function()? onChannelOpen;
  void Function()? onUnreachable;

  PeerLink? _link;
  StreamSubscription<SessionMessage>? _clientSub;
  StreamSubscription<void>? _closedSub;
  StreamSubscription<String>? _channelSub;
  StreamSubscription<bool>? _openSub;
  StreamSubscription<Object?>? _remoteSub;
  NearbyPhone? _phone;
  Timer? _reconnectWait;
  Timer? _connectTimeout;
  var _reconnecting = false;
  var _generation = 0;
  final _offers = <({String sdp, bool restart})>[];
  var _handlingOffers = false;

  Future<void> connect(NearbyPhone next, {required String id}) async {
    await close();
    final gen = _generation;
    _phone = next;
    parentId = id;
    sessionId = null;
    linkState = LinkState.connecting;
    everLive = false;
    _offers.clear();
    _armConnectTimeout(gen);
    await _openSocket(next.addresses, next.port, session: null, gen: gen);
  }

  void _armConnectTimeout(int gen) {
    _connectTimeout?.cancel();
    _connectTimeout = clock.once(parentConnectTimeout, () {
      _connectTimeout = null;
      if (gen != _generation || linkState == LinkState.live) return;
      onUnreachable?.call();
    });
  }

  Future<void> _openSocket(
    List<String> hosts,
    int port, {
    required String? session,
    required int gen,
  }) async {
    await _clientSub?.cancel();
    await _closedSub?.cancel();
    await client?.close();
    if (gen != _generation) return;
    final next = clientFactory();
    client = next;
    _clientSub = next.messages.listen((message) => onSignal?.call(message));
    _closedSub = next.closed.listen((_) => _onClosed(gen));
    await next.connectAny(hosts: hosts, port: port);
    if (gen != _generation) {
      await next.close();
      return;
    }
    next.send(SessionMessage.hello(v: 1, parentId: parentId, session: session));
    _link?.setSocketOpen(true);
  }

  Future<void> _openPeer() async {
    final gen = _generation;
    await _link?.close();
    if (gen != _generation) return;
    await _channelSub?.cancel();
    if (gen != _generation) return;
    await _openSub?.cancel();
    if (gen != _generation) return;
    final media = mediaFactory();
    this.media = media;
    final created = PeerLink(
      media: media,
      clock: clock,
      baby: false,
      onAnswer: (sdp) {
        client?.send(SessionMessage.answer(sdp: sdp));
      },
      onLink: (state) {
        linkState = state;
        if (state == LinkState.live) {
          everLive = true;
          _connectTimeout?.cancel();
          _connectTimeout = null;
        }
        onLink?.call(state);
      },
    );
    _link = created;
    _channelSub = media.channelMessages.listen((text) => onControl?.call(text));
    _openSub = media.channelOpenChanges.listen((open) {
      if (open) onChannelOpen?.call();
    });
    await _remoteSub?.cancel();
    if (gen != _generation) {
      await _dropLatePeer(created, media);
      return;
    }
    _remoteSub = media.remoteStreamChanges.listen((_) => onRemote?.call());
    await created.start();
    if (gen != _generation) {
      await _dropLatePeer(created, media);
      return;
    }
    if (media.channelOpen) onChannelOpen?.call();
  }

  Future<void> _dropLatePeer(PeerLink created, PeerMedia media) async {
    await created.close();
    if (identical(_link, created)) {
      _link = null;
      if (identical(this.media, media)) this.media = null;
    }
  }

  Future<void> handleOffer(String sdp, {required bool restart}) async {
    if (!restart &&
        !everLive &&
        _connectTimeout != null &&
        _link == null &&
        !_handlingOffers) {
      _armConnectTimeout(_generation);
    }
    _offers.add((sdp: sdp, restart: restart));
    if (_handlingOffers) return;
    _handlingOffers = true;
    try {
      while (_offers.isNotEmpty) {
        final gen = _generation;
        final next = _offers.removeAt(0);
        if (!next.restart) await _openPeer();
        if (gen != _generation) return;
        final current = _link;
        if (current == null) continue;
        await current.handleOffer(next.sdp);
      }
    } finally {
      _handlingOffers = false;
    }
  }

  void _onClosed(int gen) {
    if (gen != _generation) return;
    _link?.setSocketOpen(false);
    _scheduleReconnect(gen);
  }

  void _scheduleReconnect(int gen) {
    _reconnectWait?.cancel();
    _reconnectWait = clock.once(parentReconnectEvery, () {
      unawaited(_reconnect(gen));
    });
  }

  Future<void> _reconnect(int gen) async {
    if (gen != _generation || _reconnecting) return;
    if (client?.isOpen == true) return;
    final current = _phone;
    if (current == null) return;
    _reconnecting = true;
    final hosts = <String>[
      ...current.addresses,
      for (final found in discovery.current)
        if (found.id == current.id) ...found.addresses,
    ];
    try {
      await _openSocket(hosts, current.port, session: sessionId, gen: gen);
    } catch (_) {
      if (gen == _generation) _scheduleReconnect(gen);
    } finally {
      _reconnecting = false;
    }
  }

  Future<void> close() async {
    _generation += 1;
    _offers.clear();
    _connectTimeout?.cancel();
    _reconnectWait?.cancel();
    _connectTimeout = null;
    _reconnectWait = null;
    _reconnecting = false;
    await _channelSub?.cancel();
    await _openSub?.cancel();
    await _remoteSub?.cancel();
    await _clientSub?.cancel();
    await _closedSub?.cancel();
    _channelSub = null;
    _openSub = null;
    _remoteSub = null;
    _clientSub = null;
    _closedSub = null;
    await _link?.close();
    _link = null;
    media = null;
    await client?.close();
    client = null;
    linkState = LinkState.connecting;
  }
}
