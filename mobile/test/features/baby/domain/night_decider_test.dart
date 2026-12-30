import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/domain/night_decider.dart';

import '../../../fake_clock.dart';

void main() {
  test('automatic dark turns night on', () {
    final clock = FakeClock();
    final decider = NightDecider(clock);
    decider.setAutoNight(true);
    for (var i = 0; i < 4; i++) {
      decider.onLuma(30);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(decider.state.nightOn, isTrue);
    expect(decider.state.roomDark, isTrue);
  });

  test('light with torch off turns night off', () {
    final clock = FakeClock();
    final decider = NightDecider(clock);
    decider.setAutoNight(true);
    for (var i = 0; i < 4; i++) {
      decider.onLuma(30);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(decider.state.nightOn, isTrue);
    for (var i = 0; i < 6; i++) {
      decider.onLuma(80);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(decider.state.nightOn, isFalse);
    expect(decider.state.roomLight, isTrue);
  });

  test('manual holds until the room changes', () {
    final clock = FakeClock();
    final decider = NightDecider(clock);
    decider.setAutoNight(true);
    for (var i = 0; i < 6; i++) {
      decider.onLuma(80);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(decider.state.nightOn, isFalse);
    decider.setManualNight(true);
    expect(decider.state.nightOn, isTrue);
    for (var i = 0; i < 3; i++) {
      decider.onLuma(80);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(decider.state.nightOn, isTrue);
    for (var i = 0; i < 4; i++) {
      decider.onLuma(30);
      clock.elapse(const Duration(seconds: 1));
    }
    expect(decider.state.roomDark, isTrue);
    expect(decider.state.nightOn, isTrue);
  });
}