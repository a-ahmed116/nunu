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
  DateTime? _leftLiveAt;

  Future<void> start() async {
    _iceSub = media.ice.listen(_onIce);
    if (baby) {
      await media.openBaby();
      await _sendOffer(restart: false);
    } else {
      await media.openParent();
    }
    _first = clock.once(peerFirstConnectTimeout, () {
      if (_closed || state == LinkState.live) return;
      _markLost();
    });
  }

  Future<void> handleOffer(String sdp) async {
    if (_closed || baby) return;
    await media.acceptOffer(keepHostCandidates(sdp));
    await media.makeAnswer();
    await _waitGathered();
    final local = media.localSdp;
    if (local != null) onAnswer?.call(local);
  }

  Future<void> handleAnswer(String sdp) async {
    if (_closed || !baby) return;
    await media.acceptAnswer(keepHostCandidates(sdp));
    await media.applySenderLimits();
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
    await media.close();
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
    _leftLiveAt = null;
    _setState(LinkState.live);
    if (_liveSent) return;
    _liveSent = true;
    onLive?.call();
  }

  void _leaveLive() {
    if (state == LinkState.connecting) {
      _setState(LinkState.reconnecting);
    } else if (state == LinkState.live) {
      _setState(LinkState.reconnecting);
    } else if (state != LinkState.lost) {
      _setState(LinkState.reconnecting);
    }
    _leftLiveAt ??= clock.now();
    _lost ??= clock.once(peerLostAfter, () {
      if (_closed || state == LinkState.live) return;
      _markLost();
    });
    if (baby && _socketOpen) {
      unawaited(_restartOffer());
      _restart ??= clock.periodic(peerRestartEvery, () {
        if (_closed || state == LinkState.live || !_socketOpen) return;
        unawaited(_restartOffer());
      });
    }
  }

  void _markLost() {
    _setState(LinkState.lost);
  }

  Future<void> _restartOffer() async {
    if (_closed || !baby || state == LinkState.live) return;
    await _sendOffer(restart: true);
  }

  Future<void> _sendOffer({required bool restart}) async {
    if (_offering) return;
    _offering = true;
    try {
      await media.makeOffer(restart: restart);
      await _waitGathered();
      final local = media.localSdp;
      if (!_closed && local != null) onOffer?.call(local, restart);
    } finally {
      _offering = false;
    }
  }

  Future<void> _waitGathered() async {
    if (media.gatheringDone) return;
    final wait = Completer<void>();
    _gatherWait = wait;
    late final StreamSubscription<void> sub;
    sub = media.gathering.listen((_) {
      if (!wait.isCompleted) wait.complete();
    });
    _gather?.cancel();
    _gather = clock.once(peerGatherTimeout, () {
      if (!wait.isCompleted) wait.complete();
    });
    if (media.gatheringDone && !wait.isCompleted) wait.complete();
    await wait.future;
    _gather?.cancel();
    _gather = null;
    await sub.cancel();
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
    final wait = _gatherWait;
    if (wait != null && !wait.isCompleted) wait.complete();
  }
}
