import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/domain/motion_judge.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';

import '../../../fake_clock.dart';

void main() {
  test('triggers on two samples in a row', () {
    final clock = FakeClock();
    final judge = MotionJudge(
      clock: clock,
      sensitivity: SensitivityLevel.low,
    );
    judge.addShare(0.09);
    judge.addShare(0.1);
    expect(judge.moving, isTrue);
  });

  test('near miss on a single high sample', () {
    final clock = FakeClock();
    final judge = MotionJudge(
      clock: clock,
      sensitivity: SensitivityLevel.low,
    );
    judge.addShare(0.09);
    judge.addShare(0.01);
    expect(judge.moving, isFalse);
  });

  test('ignores motion for 3 s after scene change', () {
    final clock = FakeClock();
    final judge = MotionJudge(
      clock: clock,
      sensitivity: SensitivityLevel.low,
    );
    judge.onSceneChange();
    judge.addShare(0.2);
    judge.addShare(0.2);
    expect(judge.moving, isFalse);
    clock.elapse(const Duration(seconds: 3));
    judge.addShare(0.2);
    judge.addShare(0.2);
    expect(judge.moving, isTrue);
  });
}