import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/baby_light.dart';

import '../../../session_fakes.dart';

void main() {
  test('an adjustable phone uses only the flash at the asked level', () async {
    final capture = FakeCapture();
    final native = FakeNative()..torchAdjustable = true;
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    await light.set(true, 0.1);
    expect(light.flashOn, isTrue);
    expect(light.lampOn, isFalse);
    expect(native.torchLevels, [0.1]);
    await light.clear();
    expect(light.flashOn, isFalse);
    expect(light.lampOn, isFalse);
    expect(native.torchLevels.last, 0);
  });

  test(
    'a plain flash uses the screen below 0.8 and holds the flash down to 0.75',
    () async {
      final capture = FakeCapture();
      final native = FakeNative()..torchAdjustable = false;
      final light = BabyLight(capture: capture, native: native);
      await light.prepare();
      await light.set(true, 0.1);
      expect(light.lampOn, isTrue);
      expect(light.flashOn, isFalse);
      expect(capture.torch, isFalse);
      await light.set(true, 0.9);
      expect(light.flashOn, isTrue);
      expect(light.lampOn, isFalse);
      expect(capture.torchLevel, 1);
      await light.set(true, 0.77);
      expect(light.flashOn, isTrue);
      expect(light.lampOn, isFalse);
      await light.set(true, 0.7);
      expect(light.flashOn, isFalse);
      expect(light.lampOn, isTrue);
      await light.clear();
      expect(light.flashOn, isFalse);
      expect(light.lampOn, isFalse);
    },
  );

  test('a phone without a flash uses the screen for the whole bar', () async {
    final capture = FakeCapture()..torchPresent = false;
    final native = FakeNative()..torchAdjustable = false;
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    await light.set(true, 0.1);
    expect(light.lampOn, isTrue);
    expect(light.flashOn, isFalse);
    await light.set(true, 0.9);
    expect(light.lampOn, isTrue);
    expect(light.flashOn, isFalse);
    expect(capture.torch, isFalse);
    await light.clear();
    expect(light.lampOn, isFalse);
    expect(light.flashOn, isFalse);
  });
}
