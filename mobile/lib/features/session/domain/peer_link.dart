import 'dart:async';

import '../../../core/time/clock.dart';
import 'link_state.dart';
import 'peer_media.dart';
import 'sdp_hosts.dart';

const Duration peerGatherTimeout = Duration(seconds: 3);
const Duration peerDisconnectGrace = Duration(seconds: 2);
const Duration peerRestartEvery = Duration(seconds: 5);
const Duration peerLostAfter = Duration(seconds: 10);
const Duration peerFirstConnectTimeout = Duration(seconds: 15);
const Duration peerOfferHold = Duration(seconds: 5);

typedef PeerSdpReady = void Function(String sdp, bool restart);

class PeerLink {
  PeerLink({
    required this.media,
    required this.clock,
    required this.baby,
    this.onOffer,
    this.onAnswer,
    this.onLive,
    this.onLink,
  });

  final PeerMedia media;
  final Clock clock;
  final bool baby;
  final PeerSdpReady? onOffer;
  final void Function(String sdp)? onAnswer;
  final void Function()? onLive;
  final void Function(LinkState state)? onLink;

  LinkState state = LinkState.connecting;
  StreamSubscription<PeerIce>? _iceSub;
  Timer? _grace;
  Timer? _lost;
  Timer? _restart;
  Timer? _first;
  Timer? _gather;
  Completer<void>? _gatherWait;
  bool _closed = false;
  bool _liveSent = false;
  bool _iceUp = false;
  bool _offering = false;
  bool _socketOpen = true;
  bool _offerOpen = false;
  DateTime? _offerOpenedAt;
  String? _pendingOffer;
  bool _handlingOffer = false;
  int _gatherGeneration = 0;

  Future<void> start() async {
    _first = clock.once(peerFirstConnectTimeout, () {
      if (_closed || state == LinkState.live) return;
      _markLost();
    });
    _iceSub = media.ice.listen(_onIce);
    try {
      if (baby) {
        await media.openBaby();
        if (_closed) return;
        await _sendOffer(restart: false);
      } else {
        await media.openParent();
      }
    } catch (_) {}
    if (_closed) {
      _first?.cancel();
      _first = null;
    }
  }

  Future<void> handleOffer(String sdp) async {
    if (_closed || baby) return;
    _pendingOffer = sdp;
    if (_handlingOffer) return;
    _handlingOffer = true;
    try {
      while (_pendingOffer != null && !_closed) {
        final current = _pendingOffer!;
        _pendingOffer = null;
        await _applyOffer(current);
      }
    } finally {
      _handlingOffer = false;
    }
  }

  Future<void> handleAnswer(String sdp) async {
    if (_closed || !baby || !_offerOpen) return;
    try {
      await media.acceptAnswer(keepHostCandidates(sdp));
      if (_closed) return;
      _offerOpen = false;
      await media.applySenderLimits();
    } catch (_) {}
  }

  void setSocketOpen(bool open) {
    if (_closed) return;
    final restored = !_socketOpen && open;
    _socketOpen = open;
    if (restored && state != LinkState.live) {
      unawaited(_restartOffer());
    }
  }

  Future<void> close() async {
    _closed = true;
    _cancelTimers();
    await _iceSub?.cancel();
    _iceSub = null;
    try {
      await media.close();
    } catch (_) {}
  }

  Future<void> _applyOffer(String sdp) async {
    try {
      await media.acceptOffer(keepHostCandidates(sdp));
      if (_closed) return;
      await media.makeAnswer();
      if (_closed) return;
      await _waitGathered();
      if (_closed) return;
      final local = await media.readLocalSdp();
      if (_closed || local == null) return;
      onAnswer?.call(local);
    } catch (_) {}
  }

  void _onIce(PeerIce ice) {
    if (_closed) return;
    if (ice == PeerIce.connected || ice == PeerIce.completed) {
      _iceUp = true;
      _goLive();
      return;
    }
    if (ice == PeerIce.failed) {
      _iceUp = false;
      _grace?.cancel();
      _grace = null;
      _leaveLive();
      return;
    }
    if (ice == PeerIce.disconnected) {
      _iceUp = false;
      _grace?.cancel();
      _grace = clock.once(peerDisconnectGrace, () {
        if (_closed || _iceUp) return;
        _leaveLive();
      });
    }
  }

  void _goLive() {
    _grace?.cancel();
    _grace = null;
    _lost?.cancel();
    _lost = null;
    _restart?.cancel();
    _restart = null;
    _first?.cancel();
    _first = null;
    _offerOpen = false;
    _setState(LinkState.live);
    if (_liveSent) return;
    _liveSent = true;
    onLive?.call();
  }

  void _leaveLive() {
    if (state != LinkState.lost) {
      _setState(LinkState.reconnecting);
    }
    _lost ??= clock.once(peerLostAfter, () {
      if (_closed || state == LinkState.live) return;
      _markLost();
    });
    if (!baby) return;
    if (_socketOpen) unawaited(_restartOffer());
    _restart ??= clock.periodic(peerRestartEvery, () {
      if (_closed || state == LinkState.live || !_socketOpen) return;
      unawaited(_restartOffer());
    });
  }

  void _markLost() {
    _setState(LinkState.lost);
  }

  Future<void> _restartOffer() async {
    if (_closed || !baby || state == LinkState.live) return;
    try {
      await _sendOffer(restart: true);
    } catch (_) {}
  }

  Future<void> _sendOffer({required bool restart}) async {
    if (_offering) return;
    if (restart &&
        _offerOpen &&
        _offerOpenedAt != null &&
        clock.now().difference(_offerOpenedAt!) < peerOfferHold) {
      return;
    }
    _offering = true;
    try {
      await media.makeOffer(restart: restart);
      if (_closed) return;
      await _waitGathered();
      if (_closed) return;
      final local = await media.readLocalSdp();
      if (_closed || local == null) return;
      _offerOpen = true;
      _offerOpenedAt = clock.now();
      onOffer?.call(local, restart);
    } catch (_) {
    } finally {
      _offering = false;
    }
  }

  Future<void> _waitGathered() async {
    final generation = ++_gatherGeneration;
    _gather?.cancel();
    final previous = _gatherWait;
    if (previous != null && !previous.isCompleted) previous.complete();
    if (media.gatheringDone) return;
    final wait = Completer<void>();
    _gatherWait = wait;
    late final StreamSubscription<void> sub;
    sub = media.gathering.listen((_) {
      if (!wait.isCompleted) wait.complete();
    });
    _gather = clock.once(peerGatherTimeout, () {
      if (!wait.isCompleted) wait.complete();
    });
    if (media.gatheringDone && !wait.isCompleted) wait.complete();
    await wait.future;
    await sub.cancel();
    if (generation != _gatherGeneration) return;
    _gather?.cancel();
    _gather = null;
    if (identical(_gatherWait, wait)) _gatherWait = null;
  }

  void _setState(LinkState next) {
    if (state == next) return;
    state = next;
    onLink?.call(next);
  }

  void _cancelTimers() {
    _grace?.cancel();
    _lost?.cancel();
    _restart?.cancel();
    _first?.cancel();
    _gather?.cancel();
    _grace = null;
    _lost = null;
    _restart = null;
    _first = null;
    _gather = null;
    _gatherGeneration += 1;
    final wait = _gatherWait;
    if (wait != null && !wait.isCompleted) wait.complete();
  }
}
