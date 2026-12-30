import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/domain/wake_judge.dart';

import '../../../fake_clock.dart';

void main() {
  test('waking after quiet then sustained movement', () {
    final clock = FakeClock();
    final judge = WakeJudge(clock);
    clock.elapse(const Duration(minutes: 11));
    for (var s = 0; s < 20; s++) {
      judge.addShare(0.08);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(judge.waking, isTrue);
  });

  test('no wake without quiet period', () {
    final clock = FakeClock();
    final judge = WakeJudge(clock);
    for (var s = 0; s < 20; s++) {
      judge.addShare(0.08);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(judge.waking, isFalse);
  });

  test('no wake when movement share is too weak', () {
    final clock = FakeClock();
    final judge = WakeJudge(clock);
    clock.elapse(const Duration(minutes: 11));
    for (var s = 0; s < 20; s++) {
      judge.addShare(0.02);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(judge.waking, isFalse);
  });
}