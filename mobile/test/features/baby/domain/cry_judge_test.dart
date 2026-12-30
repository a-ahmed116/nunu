import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/domain/cry_judge.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';

import '../../../fake_clock.dart';

void main() {
  test('triggers when mean over 3 s reaches threshold', () {
    final clock = FakeClock();
    final judge = CryJudge(
      clock: clock,
      platform: CryPlatform.android,
      sensitivity: SensitivityLevel.medium,
    );
    for (var i = 0; i < 15; i++) {
      judge.addScore(0.5);
      clock.elapse(const Duration(milliseconds: 200));
    }
    expect(judge.crying, isTrue);
  });

  test('near miss stays quiet below threshold', () {
    final clock = FakeClock();
    final judge = CryJudge(
      clock: clock,
      platform: CryPlatform.android,
      sensitivity: SensitivityLevel.medium,
    );
    for (var i = 0; i < 20; i++) {
      judge.addScore(0.39);
      clock.elapse(const Duration(milliseconds: 200));
    }
    expect(judge.crying, isFalse);
  });

  test('ends after 5 s below threshold', () {
    final clock = FakeClock();
    final judge = CryJudge(
      clock: clock,
      platform: CryPlatform.android,
      sensitivity: SensitivityLevel.medium,
    );
    for (var i = 0; i < 20; i++) {
      judge.addScore(0.5);
      clock.elapse(const Duration(milliseconds: 200));
    }
    expect(judge.crying, isTrue);
    for (var i = 0; i < 30; i++) {
      judge.addScore(0.1);
      clock.elapse(const Duration(milliseconds: 200));
    }
    expect(judge.crying, isFalse);
  });

  test('scores about one second apart still start a cry', () {
    for (final gap in [
      const Duration(milliseconds: 900),
      const Duration(seconds: 1),
      const Duration(milliseconds: 1100),
    ]) {
      final clock = FakeClock();
      final judge = CryJudge(
        clock: clock,
        platform: CryPlatform.android,
        sensitivity: SensitivityLevel.medium,
      );
      for (var i = 0; i < 4; i++) {
        judge.addScore(0.5);
        clock.elapse(gap);
      }
      expect(judge.crying, isTrue, reason: 'gap $gap');
    }
  });

  test('one high score does not start a cry', () {
    final clock = FakeClock();
    final judge = CryJudge(
      clock: clock,
      platform: CryPlatform.android,
      sensitivity: SensitivityLevel.medium,
    );
    judge.addScore(0.9);
    expect(judge.crying, isFalse);
  });

  test('no score for 5 s ends a cry', () {
    final clock = FakeClock();
    final judge = CryJudge(
      clock: clock,
      platform: CryPlatform.android,
      sensitivity: SensitivityLevel.medium,
    );
    for (var i = 0; i < 15; i++) {
      judge.addScore(0.5);
      clock.elapse(const Duration(milliseconds: 200));
    }
    expect(judge.crying, isTrue);
    clock.elapse(const Duration(seconds: 5));
    judge.tick();
    expect(judge.crying, isFalse);
  });
}