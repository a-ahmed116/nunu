import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/watchdog.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';
import 'package:nunu/features/session/domain/link_state.dart';

import '../../../fake_clock.dart';

Watchdog _setup(FakeClock clock) {
  final dog = Watchdog(clock);
  dog.start();
  dog.setLink(LinkState.live);
  return dog;
}

void main() {
  test('lost after 10 s without status is a fault', () {
    final clock = FakeClock();
    final dog = _setup(clock);
    clock.elapse(const Duration(seconds: 9));
    dog.tick();
    expect(dog.snapshot, WatchdogSnapshot.idle);
    clock.elapse(const Duration(seconds: 1));
    dog.tick();
    expect(
      dog.snapshot,
      const WatchdogSnapshot(faults: [FaultKind.lost]),
    );
  });

  test('clearing all faults empties the snapshot', () {
    final clock = FakeClock();
    final dog = _setup(clock);
    dog.receiveFault(FaultKind.mic);
    expect(dog.snapshot.faults, [FaultKind.mic]);
    dog.receiveStatus([]);
    expect(dog.snapshot.faults, isEmpty);
  });

  test('connecting for 10 s raises no fault', () {
    final clock = FakeClock();
    final dog = Watchdog(clock);
    dog.start();
    dog.setLink(LinkState.connecting);
    clock.elapse(const Duration(seconds: 10));
    dog.tick();
    expect(dog.snapshot, WatchdogSnapshot.idle);
  });

  test('wall clock jumps do not change the silence limit', () {
    final clock = FakeClock();
    final dog = _setup(clock);
    dog.receiveStatus([]);
    clock.jumpWall(const Duration(hours: -1));
    clock.elapse(const Duration(seconds: 9));
    dog.tick();
    expect(dog.snapshot, WatchdogSnapshot.idle);
    clock.elapse(const Duration(seconds: 1));
    dog.tick();
    expect(
      dog.snapshot,
      const WatchdogSnapshot(faults: [FaultKind.lost]),
    );

    final clockForward = FakeClock();
    final dogForward = _setup(clockForward);
    dogForward.receiveStatus([]);
    clockForward.jumpWall(const Duration(hours: 1));
    dogForward.tick();
    expect(dogForward.snapshot, WatchdogSnapshot.idle);
    clockForward.elapse(const Duration(seconds: 10));
    dogForward.tick();
    expect(
      dogForward.snapshot,
      const WatchdogSnapshot(faults: [FaultKind.lost]),
    );
  });
}