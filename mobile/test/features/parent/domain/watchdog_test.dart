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
  test('lost after 10 s without status raises siren', () {
    final clock = FakeClock();
    final dog = _setup(clock);
    clock.elapse(const Duration(seconds: 9));
    dog.tick();
    expect(dog.snapshot, WatchdogSnapshot.idle);
    clock.elapse(const Duration(seconds: 1));
    dog.tick();
    expect(
      dog.snapshot,
      const WatchdogSnapshot(faults: [FaultKind.lost], sirenNeeded: true),
    );
  });

  test('stop alarm stays quiet until a new fault appears', () {
    final clock = FakeClock();
    final dog = _setup(clock);
    dog.receiveFault(FaultKind.camera);
    expect(dog.snapshot.sirenNeeded, isTrue);
    dog.acknowledge();
    expect(dog.snapshot.sirenNeeded, isFalse);
    dog.receiveStatus([FaultKind.camera]);
    expect(dog.snapshot.sirenNeeded, isFalse);
    dog.receiveStatus([FaultKind.camera, FaultKind.mic]);
    expect(dog.snapshot.sirenNeeded, isTrue);
  });

  test('clearing all faults stops the siren', () {
    final clock = FakeClock();
    final dog = _setup(clock);
    dog.receiveFault(FaultKind.mic);
    expect(dog.snapshot.sirenNeeded, isTrue);
    dog.receiveStatus([]);
    expect(dog.snapshot.faults, isEmpty);
    expect(dog.snapshot.sirenNeeded, isFalse);
  });

  test('connecting for 10 s does not raise the siren', () {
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
      const WatchdogSnapshot(faults: [FaultKind.lost], sirenNeeded: true),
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
      const WatchdogSnapshot(faults: [FaultKind.lost], sirenNeeded: true),
    );
  });
}