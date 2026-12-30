import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/connection_timer.dart';
import 'package:nunu/features/session/domain/link_state.dart';

import '../../../fake_clock.dart';

void main() {
  test('starts at first live and runs through reconnecting', () {
    final clock = FakeClock();
    final timer = ConnectionTimer(clock);
    timer.onLink(LinkState.connecting);
    expect(timer.elapsed, Duration.zero);
    timer.onLink(LinkState.live);
    clock.elapse(const Duration(seconds: 30));
    timer.onLink(LinkState.reconnecting);
    clock.elapse(const Duration(seconds: 15));
    expect(timer.elapsed, const Duration(seconds: 45));
  });

  test('freezes while lost and continues when live returns', () {
    final clock = FakeClock();
    final timer = ConnectionTimer(clock);
    timer.onLink(LinkState.live);
    clock.elapse(const Duration(seconds: 10));
    timer.onLink(LinkState.lost);
    clock.elapse(const Duration(minutes: 5));
    expect(timer.elapsed, const Duration(seconds: 10));
    timer.onLink(LinkState.live);
    clock.elapse(const Duration(seconds: 5));
    expect(timer.elapsed, const Duration(seconds: 15));
  });

  test('resets only when session ends', () {
    final clock = FakeClock();
    final timer = ConnectionTimer(clock);
    timer.onLink(LinkState.live);
    clock.elapse(const Duration(seconds: 20));
    timer.endSession();
    expect(timer.elapsed, Duration.zero);
    timer.onLink(LinkState.live);
    expect(timer.elapsed, Duration.zero);
    clock.elapse(const Duration(seconds: 3));
    expect(timer.elapsed, const Duration(seconds: 3));
  });
}