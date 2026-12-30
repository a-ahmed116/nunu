import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/domain/motion_judge.dart';
import 'package:nunu/features/baby/domain/scene_quiet.dart';
import 'package:nunu/features/baby/domain/wake_judge.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';

import '../../../fake_clock.dart';

void main() {
  test('one scene change hides samples from motion and waking for 3 s', () {
    final clock = FakeClock();
    final scene = SceneQuiet(clock);
    final motion = MotionJudge(
      clock: clock,
      sensitivity: SensitivityLevel.low,
      scene: scene,
    );
    final wake = WakeJudge(clock, scene: scene);
    clock.elapse(const Duration(minutes: 11));
    scene.markChange();
    motion.addShare(0.2);
    motion.addShare(0.2);
    wake.addShare(0.2);
    expect(motion.moving, isFalse);
    expect(scene.ignoring, isTrue);
    clock.elapse(const Duration(seconds: 3));
    expect(scene.ignoring, isFalse);
    motion.addShare(0.2);
    motion.addShare(0.2);
    expect(motion.moving, isTrue);
  });
}
