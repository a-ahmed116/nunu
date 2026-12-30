import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/night_log.dart';
import 'package:nunu/features/session/domain/event_kind.dart';

void main() {
  test('converts baby event time with session start', () {
    final log = NightLog();
    final sessionStart = DateTime.utc(2026, 6, 1, 22, 0);
    log.recordEvent(
      id: 1,
      kind: EventKind.cry,
      atMs: 90_000,
      sessionStart: sessionStart,
    );
    expect(log.events.single.at, sessionStart.add(const Duration(seconds: 90)));
  });

  test('keeps peak level per minute', () {
    final log = NightLog();
    final base = DateTime.utc(2026, 6, 1, 22, 3, 40);
    log.recordLevel(0.2, base);
    log.recordLevel(0.9, base.add(const Duration(seconds: 10)));
    log.recordLevel(0.5, base.add(const Duration(seconds: 15)));
    expect(log.minutes, hasLength(1));
    expect(log.minutes.single.peak, 0.9);
  });

  test('trims to 240 minutes and 200 events', () {
    final log = NightLog();
    final base = DateTime.utc(2026, 6, 1, 0, 0);
    for (var i = 0; i < nightLogMaxMinutes + 5; i++) {
      log.recordLevel(0.1, base.add(Duration(minutes: i)));
    }
    expect(log.minutes, hasLength(nightLogMaxMinutes));
    final sessionStart = DateTime.utc(2026, 6, 1);
    for (var i = 0; i < nightLogMaxEvents + 3; i++) {
      log.recordEvent(
        id: i,
        kind: EventKind.move,
        atMs: i,
        sessionStart: sessionStart,
      );
    }
    expect(log.events, hasLength(nightLogMaxEvents));
  });
}