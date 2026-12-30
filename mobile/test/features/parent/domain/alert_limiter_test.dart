import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/alert_limiter.dart';
import 'package:nunu/features/session/domain/event_kind.dart';

import '../../../fake_clock.dart';

void main() {
  test('same kind at most once per 60 s', () {
    final clock = FakeClock();
    final limiter = AlertLimiter(clock);
    expect(limiter.allow(EventKind.cry), isTrue);
    expect(limiter.allow(EventKind.cry), isFalse);
    clock.elapse(const Duration(seconds: 59));
    expect(limiter.allow(EventKind.cry), isFalse);
    clock.elapse(const Duration(seconds: 1));
    expect(limiter.allow(EventKind.cry), isTrue);
    expect(limiter.allow(EventKind.move), isTrue);
  });
}