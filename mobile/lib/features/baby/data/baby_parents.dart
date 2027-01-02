import 'dart:async';

import '../../../core/time/clock.dart';
import '../../session/data/session_server.dart';
import '../../session/domain/peer_media_factory.dart';
import '../../session/domain/peer_message.dart';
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
    required this.onChanged,
    required this.onBusy,
    required this.onCommand,
    required this.buildStatus,
    required this.onLive,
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
  final void Function() onChanged;
  final Future<void> Function() onBusy;
  final void Function(BabyParent parent, PeerMessage message) onCommand;
  final PeerMessage Function(BabyParent parent, bool crying) buildStatus;
  final void Function() onLive;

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
      onCommand: (command) => onCommand(_parents[sessionId]!, command),
      buildStatus: (crying) => buildStatus(created, crying),
      onLive: onLive,
    );
    _parents[sessionId] = parent;
    camera.setWatching(isNotEmpty);
    night.setWatching(isNotEmpty);
    camera.wakeAudio();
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
    night.setWatching(isNotEmpty);
    onChanged();
  }

  Future<void> drop(String sessionId) async {
    final parent = _parents.remove(sessionId);
    if (parent == null) return;
    await parent.close();
    camera.setWatching(isNotEmpty);
    night.setWatching(isNotEmpty);
    await onBusy();
    onChanged();
  }

  Future<void> closeAll() async {
    for (final parent in List<BabyParent>.from(_parents.values)) {
      await parent.close();
    }
    _parents.clear();
  }
}
