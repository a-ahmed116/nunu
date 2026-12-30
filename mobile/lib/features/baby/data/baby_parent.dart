import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../core/time/clock.dart';
import '../../session/data/session_server.dart';
import '../../session/domain/command_limiter.dart';
import '../../session/domain/control_protocol.dart';
import '../../session/domain/event_kind.dart';
import '../../session/domain/link_state.dart';
import '../../session/domain/peer_link.dart';
import '../../session/domain/peer_media.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
import '../../session/domain/sensitivity_level.dart';
import '../../session/domain/session_message.dart';
import '../../session/domain/torch_state.dart';
import '../domain/cry_judge.dart';
import '../domain/motion_judge.dart';
import '../domain/scene_quiet.dart';

const Duration dropHold = Duration(minutes: 10);

class BabyParent {
  BabyParent({
    required this.sessionId,
    required this.parentId,
    required this.clock,
    required this.mediaFactory,
    required this.scene,
    required this.cryPlatform,
    required this.sendSignal,
  })  : cry = CryJudge(
          clock: clock,
          platform: cryPlatform,
          sensitivity: SensitivityLevel.medium,
        ),
        motion = MotionJudge(
          clock: clock,
          sensitivity: SensitivityLevel.low,
          scene: scene,
        ),
        protocol = ControlProtocol(
          CommandLimiter(clock),
          side: ControlSide.baby,
        ),
        welcomeAt = clock.uptime();

  final String sessionId;
  final String parentId;
  final Clock clock;
  final PeerMediaFactory mediaFactory;
  final SceneQuiet scene;
  final CryPlatform cryPlatform;
  final Future<void> Function(SessionClientHandle handle, SessionMessage message)
      sendSignal;
  final CryJudge cry;
  final MotionJudge motion;
  final ControlProtocol protocol;
  final Duration welcomeAt;

  SessionClientHandle? handle;
  PeerMedia? media;
  PeerLink? link;
  StreamSubscription<String>? channelSub;
  StreamSubscription<bool>? openSub;
  Timer? dropTimer;
  var eventId = 0;
  var cryWas = false;
  var moveWas = false;
  int? cryEventId;
  Duration? cryStartedAt;
  void Function(PeerMessage message)? onCommand;
  void Function()? onChannelOpen;

  bool get connected => handle != null;
  bool get channelOpen => media?.channelOpen == true;
  bool get linkLive => link?.state == LinkState.live;

  int atMs() {
    final ms = (clock.uptime() - welcomeAt).inMilliseconds;
    if (ms < 0) return 0;
    if (ms > peerEventMaxMs) return peerEventMaxMs;
    return ms;
  }

  Future<void> attach(
    SessionClientHandle next, {
    required Object? localStream,
    required bool keepLink,
  }) async {
    dropTimer?.cancel();
    dropTimer = null;
    handle = next;
    if (keepLink && linkLive) {
      link?.setSocketOpen(true);
      await sendStatus();
      return;
    }
    await openLink(localStream);
  }

  Future<void> openLink(Object? localStream) async {
    await closeLink();
    final media = mediaFactory(
      localStream: localStream is MediaStream ? localStream : null,
    );
    this.media = media;
    final handle = this.handle;
    late final PeerLink link;
    link = PeerLink(
      media: media,
      clock: clock,
      baby: true,
      onOffer: (sdp, restart) {
        if (handle == null) return;
        unawaited(
          sendSignal(handle, SessionMessage.offer(sdp: sdp, restart: restart)),
        );
      },
    );
    this.link = link;
    channelSub = media.channelMessages.listen((text) {
      final message = protocol.read(text);
      if (message != null) onCommand?.call(message);
    });
    openSub = media.channelOpenChanges.listen((open) {
      if (open) {
        unawaited(sendStatus());
        onChannelOpen?.call();
      }
    });
    await link.start();
    if (media.channelOpen) await sendStatus();
  }

  void holdDrop(void Function() onExpire) {
    handle = null;
    link?.setSocketOpen(false);
    dropTimer?.cancel();
    dropTimer = clock.once(dropHold, onExpire);
  }

  Future<void> send(PeerMessage message) async {
    if (!channelOpen) return;
    final encoded = protocol.write(message);
    if (encoded == null) return;
    try {
      await media?.sendChannel(encoded);
    } catch (_) {}
  }

  Future<void> sendStatus() => send(
        PeerMessage.status(
          battery: statusBattery,
          charging: statusCharging,
          camera: statusCamera,
          mic: statusMic,
          torch: statusTorch,
          night: statusNight,
          nightAuto: statusNightAuto,
          crying: cry.crying,
        ),
      );

  double? statusBattery;
  var statusCharging = false;
  var statusCamera = true;
  var statusMic = true;
  var statusTorch = TorchState.off;
  var statusNight = false;
  var statusNightAuto = true;

  Future<void> emitCryEdges() async {
    final now = cry.crying;
    if (!cryWas && now) {
      cryEventId = eventId++;
      cryStartedAt = clock.uptime();
      await send(
        PeerMessage.event(
          id: cryEventId!,
          kind: EventKind.cry,
          at: atMs(),
          ms: null,
        ),
      );
    } else if (cryWas && !now && cryEventId != null && cryStartedAt != null) {
      final length = (clock.uptime() - cryStartedAt!).inMilliseconds;
      await send(
        PeerMessage.event(
          id: cryEventId!,
          kind: EventKind.cry,
          at: atMs(),
          ms: length < 0 ? 0 : length,
        ),
      );
      cryEventId = null;
      cryStartedAt = null;
    }
    cryWas = now;
  }

  Future<void> emitMoveEdge() async {
    final now = motion.moving;
    if (!moveWas && now) {
      await send(
        PeerMessage.event(
          id: eventId++,
          kind: EventKind.move,
          at: atMs(),
          ms: null,
        ),
      );
    }
    moveWas = now;
  }

  Future<void> closeLink() async {
    await openSub?.cancel();
    await channelSub?.cancel();
    openSub = null;
    channelSub = null;
    await link?.close();
    link = null;
    media = null;
  }

  Future<void> close() async {
    dropTimer?.cancel();
    dropTimer = null;
    await closeLink();
  }
}
