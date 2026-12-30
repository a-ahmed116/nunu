import 'dart:async';

import '../../../core/time/clock.dart';
import '../../session/domain/event_kind.dart';
import '../../session/domain/peer_message.dart';
import '../domain/scene_quiet.dart';
import '../domain/wake_judge.dart';
import 'baby_parent.dart';

class BabyEvents {
  BabyEvents({required this.clock, required this.scene})
      : wake = WakeJudge(clock, scene: scene);

  final Clock clock;
  final SceneQuiet scene;
  WakeJudge wake;
  var wakeWas = false;

  void reset() {
    wake = WakeJudge(clock, scene: scene);
    wakeWas = false;
  }

  void addCry(Iterable<BabyParent> parents, double score) {
    for (final parent in parents) {
      parent.cry.addScore(score);
    }
  }

  void addMotion(Iterable<BabyParent> parents, double share) {
    for (final parent in parents) {
      parent.motion.addShare(share);
    }
    wake.addShare(share);
  }

  void tick(Iterable<BabyParent> parents) {
    for (final parent in parents) {
      parent.cry.tick();
    }
  }

  Future<void> emitCry(Iterable<BabyParent> parents) async {
    for (final parent in List<BabyParent>.from(parents)) {
      await parent.emitCryEdges();
    }
  }

  Future<void> emitMotion(List<BabyParent> connected) async {
    for (final parent in List<BabyParent>.from(connected)) {
      await parent.emitMoveEdge();
    }
    final waking = wake.waking;
    if (!wakeWas && waking) {
      wakeWas = true;
      for (final parent in List<BabyParent>.from(connected)) {
        await parent.send(
          PeerMessage.event(
            id: parent.eventId++,
            kind: EventKind.wake,
            at: parent.atMs(),
            ms: null,
          ),
        );
      }
    }
    wakeWas = waking;
  }

  void sceneChange(Iterable<BabyParent> parents) {
    for (final parent in List<BabyParent>.from(parents)) {
      parent.motion.onSceneChange();
    }
    wake.onSceneChange();
  }
}
