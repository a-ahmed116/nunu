import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/baby_camera.dart';
import 'package:nunu/features/baby/data/night_control.dart';
import 'package:nunu/features/baby/domain/scene_quiet.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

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

  test('end clears watching so the next wait does not glow', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = FakeCapture();
    final camera = BabyCamera(clock: clock, capture: capture, native: native);
    final night = NightControl(
      clock: clock,
      native: native,
      camera: camera,
      scene: SceneQuiet(clock),
    );
    addTearDown(() async {
      await night.close();
      await camera.close();
      await native.close();
    });
    night.setWatching(true);
    night.setManualNight(true);
    for (var i = 0; i < 8; i++) {
      night.onLuma(8);
      clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(native.brightness, contains(glowBrightness));
    await night.close();
    night.reset();
    native.brightness.clear();
    night.setManualNight(true);
    for (var i = 0; i < 8; i++) {
      night.onLuma(8);
      clock.elapse(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(native.brightness, isNot(contains(glowBrightness)));
  });
}
