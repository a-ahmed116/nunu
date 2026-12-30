import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/night_control.dart';

void main() {
  test('glow wins over dimmed, then dimmed, then the phone level', () {
    expect(
      screenBrightness((night: true, glow: true, dimmed: true, lamp: null)),
      glowBrightness,
    );
    expect(
      screenBrightness((night: false, glow: false, dimmed: true, lamp: null)),
      dimBrightness,
    );
    expect(
      screenBrightness((night: false, glow: false, dimmed: false, lamp: null)),
      isNull,
    );
    expect(
      screenBrightness((night: true, glow: true, dimmed: true, lamp: 0.4)),
      0.4,
    );
  });
}
