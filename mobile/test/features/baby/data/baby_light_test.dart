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

  test('a fixed flash turns fully on at 0.1 and uses no lamp', () async {
    final capture = FakeCapture();
    final native = FakeNative()..torchAdjustable = false;
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    await light.set(true, 0.1);
    expect(light.flashOn, isTrue);
    expect(light.lampOn, isFalse);
    expect(capture.torch, isTrue);
    expect(capture.torchLevel, 1);
    await light.set(true, 0.9);
    expect(light.flashOn, isTrue);
    expect(light.lampOn, isFalse);
    expect(capture.torchLevel, 1);
    await light.clear();
    expect(light.flashOn, isFalse);
    expect(light.lampOn, isFalse);
  });

  test('a flash missed at the start is used on the next light', () async {
    final capture = FakeCapture()..torchPresent = false;
    final native = FakeNative()..torchAdjustable = false;
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    expect(light.hasFlash, isFalse);
    capture.torchPresent = true;
    await light.set(true, 0.1);
    expect(light.flashOn, isTrue);
    expect(light.lampOn, isFalse);
    expect(capture.torch, isTrue);
  });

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

  test('off during a running set ends with the flash off', () async {
    final capture = FakeCapture();
    final native = FakeNative()
      ..torchAdjustable = true
      ..torchDelay = const Duration(milliseconds: 40);
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    final turningOn = light.set(true, 0.4);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await light.clear();
    await turningOn;
    expect(light.on, isFalse);
    expect(light.flashOn, isFalse);
    expect(native.torchLevels.last, 0);
  });

  test('a failed adjustable flash stays off', () async {
    final capture = FakeCapture();
    final native = FakeNative()
      ..torchAdjustable = true
      ..torchOk = false;
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    await light.set(true, 0.4);
    expect(light.on, isFalse);
    expect(light.flashOn, isFalse);
    expect(light.lampOn, isFalse);
  });

  test('a refused fixed flash stays off', () async {
    final capture = FakeCapture()..torchOk = false;
    final native = FakeNative()..torchAdjustable = false;
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    await light.set(true, 0.1);
    expect(light.flashOn, isFalse);
    expect(light.lampOn, isFalse);
    expect(light.on, isFalse);
  });

  test('many fast levels apply the last one', () async {
    final capture = FakeCapture();
    final native = FakeNative()
      ..torchAdjustable = true
      ..torchDelay = const Duration(milliseconds: 30);
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    final first = light.set(true, 0.2);
    final second = light.set(true, 0.5);
    final third = light.set(true, 0.9);
    await Future.wait([first, second, third]);
    expect(light.level, 0.9);
    expect(native.torchLevels.where((level) => level > 0).last, 0.9);
    expect(light.flashOn, isTrue);
  });

  test('a failed on is tried again on the next set', () async {
    final capture = FakeCapture();
    final native = FakeNative()
      ..torchAdjustable = true
      ..torchOk = false;
    final light = BabyLight(capture: capture, native: native);
    await light.prepare();
    await light.set(true, 0.4);
    expect(light.on, isFalse);
    native.torchOk = true;
    await light.set(true, 0.4);
    expect(light.on, isTrue);
    expect(native.torchLevels.last, 0.4);
  });
}
