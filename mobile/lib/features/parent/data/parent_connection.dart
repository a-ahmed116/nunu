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
  PeerLink? link;
  StreamSubscription<SessionMessage>? clientSub;
  StreamSubscription<void>? closedSub;
  StreamSubscription<String>? channelSub;
  StreamSubscription<bool>? openSub;
  NearbyPhone? phone;
  String? sessionId;
  String parentId = '';
  Timer? reconnectWait;
  Timer? connectTimeout;
  var reconnecting = false;
  var generation = 0;
  LinkState linkState = LinkState.connecting;
  String? pendingOffer;
  var everLive = false;
  bool get linkLive => linkState == LinkState.live;
  StreamSubscription<Object?>? remoteSub;
  void Function()? onRemote;

  void Function(SessionMessage message)? onSignal;
  void Function(String text)? onControl;
  void Function(LinkState state)? onLink;
  void Function()? onChannelOpen;
  void Function()? onUnreachable;
  void Function()? onSocketLost;

  Future<void> connect(NearbyPhone next, {required String id}) async {
    await close();
    final gen = generation;
    phone = next;
    parentId = id;
    sessionId = null;
    linkState = LinkState.connecting;
    everLive = false;
    pendingOffer = null;
    connectTimeout = clock.once(parentConnectTimeout, () {
      if (gen != generation || linkState == LinkState.live) return;
      onUnreachable?.call();
    });
    await openSocket(next.addresses, next.port, session: null, gen: gen);
  }

  Future<void> openSocket(
    List<String> hosts,
    int port, {
    required String? session,
    required int gen,
  }) async {
    await clientSub?.cancel();
    await closedSub?.cancel();
    await client?.close();
    if (gen != generation) return;
    final next = clientFactory();
    client = next;
    clientSub = next.messages.listen((message) => onSignal?.call(message));
    closedSub = next.closed.listen((_) => _onClosed(gen));
    await next.connectAny(hosts: hosts, port: port);
    if (gen != generation) {
      await next.close();
      return;
    }
    next.send(SessionMessage.hello(v: 1, parentId: parentId, session: session));
    link?.setSocketOpen(true);
  }

  Future<void> keepOrOpenPeer({required bool sameSession}) async {
    if (sameSession && linkLive) {
      link?.setSocketOpen(true);
      return;
    }
    await openPeer();
  }

  Future<void> openPeer() async {
    await link?.close();
    await channelSub?.cancel();
    await openSub?.cancel();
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
          connectTimeout?.cancel();
        }
        onLink?.call(state);
      },
    );
    link = created;
    channelSub = media.channelMessages.listen((text) => onControl?.call(text));
    openSub = media.channelOpenChanges.listen((open) {
      if (open) onChannelOpen?.call();
    });
    await remoteSub?.cancel();
    remoteSub = media.remoteStreamChanges.listen((_) => onRemote?.call());
    await created.start();
    final pending = pendingOffer;
    pendingOffer = null;
    if (pending != null) await created.handleOffer(pending);
    if (media.channelOpen) onChannelOpen?.call();
  }

  Future<void> handleOffer(String sdp) async {
    final current = link;
    if (current == null) {
      pendingOffer = sdp;
      return;
    }
    await current.handleOffer(sdp);
  }

  void _onClosed(int gen) {
    if (gen != generation) return;
    link?.setSocketOpen(false);
    onSocketLost?.call();
    _scheduleReconnect(gen);
  }

  void _scheduleReconnect(int gen) {
    reconnectWait?.cancel();
    reconnectWait = clock.once(parentReconnectEvery, () {
      unawaited(_reconnect(gen));
    });
  }

  Future<void> _reconnect(int gen) async {
    if (gen != generation || reconnecting) return;
    if (client?.isOpen == true) return;
    final current = phone;
    if (current == null) return;
    reconnecting = true;
    final hosts = <String>[
      ...current.addresses,
      for (final found in discovery.current)
        if (found.id == current.id) ...found.addresses,
    ];
    try {
      await openSocket(hosts, current.port, session: sessionId, gen: gen);
    } catch (_) {
      if (gen == generation) _scheduleReconnect(gen);
    } finally {
      reconnecting = false;
    }
  }

  Future<void> close() async {
    generation += 1;
    connectTimeout?.cancel();
    reconnectWait?.cancel();
    connectTimeout = null;
    reconnectWait = null;
    reconnecting = false;
    await channelSub?.cancel();
    await openSub?.cancel();
    await remoteSub?.cancel();
    await clientSub?.cancel();
    await closedSub?.cancel();
    channelSub = null;
    openSub = null;
    remoteSub = null;
    clientSub = null;
    closedSub = null;
    await link?.close();
    link = null;
    media = null;
    await client?.close();
    client = null;
    linkState = LinkState.connecting;
  }
}
