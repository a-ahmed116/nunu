import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/parent/domain/battery_alerts.dart';

List<int?> _run(List<(double?, bool)> readings) {
  var fired = <int>[];
  return readings.map((reading) {
    final result = evaluateBatteryAlert(fired, reading.$1, reading.$2);
    fired = result.fired;
    return result.alert;
  }).toList();
}

void main() {
  test('21 to 19 alerts once until re-armed', () {
    expect(
      _run([
        (0.21, false),
        (0.20, false),
        (0.19, false),
        (0.20, false),
      ]),
      [null, 20, null, null],
    );
  });

  test('no repeat until re-armed five points higher', () {
    expect(
      _run([
        (0.20, false),
        (0.24, false),
        (0.20, false),
        (0.25, false),
        (0.20, false),
      ]),
      [20, null, null, null, 20],
    );
  });

  test('none while charging then alerts after unplug', () {
    expect(
      _run([
        (0.20, false),
        (0.15, true),
        (0.15, false),
      ]),
      [20, null, 20],
    );
  });
}