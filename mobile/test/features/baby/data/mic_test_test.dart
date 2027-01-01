import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/baby_camera.dart';
import 'package:nunu/features/baby/data/mic_test.dart';
import 'package:nunu/features/baby/domain/baby_session_repository.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  late FakeClock clock;
  late FakeCapture capture;
  late FakeNative native;
  late BabyCamera camera;
  var linked = false;

  setUp(() async {
    linked = false;
    clock = FakeClock();
    capture = FakeCapture();
    native = FakeNative();
    camera = BabyCamera(clock: clock, capture: capture, native: native)
      ..parentsPresent = () => linked;
    await camera.ensureOpen();
    camera.onLuma();
    await _settle();
    expect(capture.listens, 1);
    expect(camera.mic, BabyMic.checking);
  });

  tearDown(() async {
    await camera.close();
    await native.close();
  });

  test('loudness passes the test and stops recording', () async {
    camera.onLoudness();
    await _settle();
    expect(camera.mic, BabyMic.ok);
    expect(capture.stops, [false]);
  });

  test('4 s without loudness is silent', () async {
    clock.elapse(micTestLimit);
    await _settle();
    expect(camera.mic, BabyMic.silent);
    expect(capture.stops, [false]);
  });

  test('sound after a silent verdict makes the microphone ok', () async {
    clock.elapse(micTestLimit);
    await _settle();
    camera.onLoudness();
    expect(camera.mic, BabyMic.ok);
  });

  test('a parent going live cancels with no verdict', () async {
    linked = true;
    camera.cancelMicTest();
    await _settle();
    clock.elapse(micTestLimit);
    await _settle();
    expect(camera.mic, BabyMic.checking);
    expect(capture.stops, [true]);
  });

  test('close during the test leaves nothing recording', () async {
    await camera.close();
    expect(capture.listening, isFalse);
    expect(capture.stops, [false]);
    expect(capture.current, isNull);
  });
}
