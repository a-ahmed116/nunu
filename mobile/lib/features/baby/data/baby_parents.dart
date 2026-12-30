import 'dart:async';

import '../../../core/time/clock.dart';
import '../../session/data/session_server.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
import '../../session/domain/torch_state.dart';
import '../domain/cry_judge.dart';
import '../domain/scene_quiet.dart';
import 'baby_camera.dart';
import 'baby_parent.dart';
import 'night_control.dart';

class BabyParents {
  BabyParents({
    required this.clock,
    required this.mediaFactory,
    required this.scene,
    required this.cryPlatform,
    required this.camera,
    required this.night,
    required this.serverOf,
    required this.streamOf,
    required this.running,
    required this.batteryOf,
    required this.chargingOf,
    required this.autoNightOf,
    required this.onAutoNight,
    required this.onTorch,
    required this.onChanged,
    required this.onBusy,
    required this.cameraOk,
    required this.micOk,
  });

  final Clock clock;
  final PeerMediaFactory mediaFactory;
  final SceneQuiet scene;
  final CryPlatform cryPlatform;
  final BabyCamera camera;
  final NightControl night;
  final SessionServer? Function() serverOf;
  final Object? Function() streamOf;
  final bool Function() running;
  final double? Function() batteryOf;
  final bool Function() chargingOf;
  final bool Function() autoNightOf;
  final void Function(bool value) onAutoNight;
  final Future<void> Function(bool on) onTorch;
  final void Function() onChanged;
  final Future<void> Function() onBusy;
  final bool Function(BabyParent parent) cameraOk;
  final bool Function(BabyParent parent) micOk;

  final _parents = <String, BabyParent>{};

  bool get isEmpty => _parents.isEmpty;

  bool get isNotEmpty => _parents.isNotEmpty;

  int get length => _parents.length;

  Iterable<BabyParent> get all => _parents.values;

  List<BabyParent> get connected =>
      _parents.values.where((parent) => parent.connected).toList();

  BabyParent? operator [](String sessionId) => _parents[sessionId];

  bool contains(String sessionId) => _parents.containsKey(sessionId);

  void forEach(void Function(BabyParent parent) action) {
    for (final parent in List<BabyParent>.from(_parents.values)) {
      action(parent);
    }
  }

  Future<void> hello(SessionClientHandle handle) async {
    final sessionId = handle.sessionId;
    if (sessionId == null) return;
    var parent = _parents[sessionId];
    final resume = parent != null;
    late final BabyParent created;
    parent ??= created = BabyParent(
      sessionId: sessionId,
      parentId: handle.parentId ?? '',
      clock: clock,
      mediaFactory: mediaFactory,
      scene: scene,
      cryPlatform: cryPlatform,
      sendSignal: (client, message) async {
        await serverOf()?.send(client, message);
      },
      onCommand: (command) => _onCommand(_parents[sessionId]!, command),
      buildStatus: (crying) => PeerMessage.status(
        battery: batteryOf(),
        charging: chargingOf(),
        camera: cameraOk(created),
        mic: micOk(created),
        torch: !camera.torchAvailable
            ? TorchState.none
            : (camera.torchOn ? TorchState.on : TorchState.off),
        night: night.state.nightOn,
        nightAuto: autoNightOf(),
        crying: crying,
      ),
    );
    _parents[sessionId] = parent;
    camera.setWatching(isNotEmpty);
    await camera.ensureOpen();
    if (!running() || !contains(sessionId)) return;
    if (handle.left) {
      if (resume) {
        parent.holdDrop(() {
          unawaited(drop(sessionId));
        });
      } else {
        await drop(sessionId);
      }
      return;
    }
    await parent.attach(
      handle,
      localStream: streamOf(),
      keepLink: resume && parent.linkLive,
    );
    await onBusy();
    onChanged();
  }

  Future<void> left(SessionLeft left) async {
    final sessionId = left.sessionId;
    if (sessionId == null) return;
    if (left.bye) {
      await drop(sessionId);
      return;
    }
    final parent = _parents[sessionId];
    if (parent == null) return;
    parent.holdDrop(() {
      unawaited(drop(sessionId));
    });
    camera.setWatching(isNotEmpty);
    onChanged();
  }

  Future<void> drop(String sessionId) async {
    final parent = _parents.remove(sessionId);
    if (parent == null) return;
    await parent.close();
    camera.setWatching(isNotEmpty);
    if (isEmpty) {
      await camera.close();
      await night.close();
    }
    await onBusy();
    onChanged();
  }

  Future<void> closeAll() async {
    for (final parent in List<BabyParent>.from(_parents.values)) {
      await parent.close();
    }
    _parents.clear();
  }

  void _onCommand(BabyParent parent, PeerMessage message) {
    if (message is SettingsMessage) {
      parent.cry.sensitivity = message.cry;
      parent.motion.sensitivity = message.move;
      onAutoNight(message.autoNight);
      night.setAutoNight(message.autoNight);
    } else if (message is TorchMessage) {
      unawaited(onTorch(message.on));
    } else if (message is NightMessage) {
      night.setManualNight(message.on);
    }
  }
}
