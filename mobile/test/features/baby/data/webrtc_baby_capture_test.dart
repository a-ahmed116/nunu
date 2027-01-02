import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/baby/data/webrtc_baby_capture.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> calls;
  late List<String> disposedStreams;

  setUp(() {
    calls = <String>[];
    disposedStreams = <String>[];
    var streamCount = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('FlutterWebRTC.Method'),
          (call) async {
            if (call.method == 'initialize') return null;
            if (call.method == 'getUserMedia') {
              final args = Map<Object?, Object?>.from(call.arguments as Map);
              final constraints = Map<Object?, Object?>.from(
                args['constraints'] as Map,
              );
              final hasVideo =
                  constraints['video'] != null && constraints['video'] != false;
              final hasAudio =
                  constraints['audio'] != null && constraints['audio'] != false;
              streamCount += 1;
              if (hasVideo) {
                calls.add('getUserMedia:video');
                return <String, Object?>{
                  'streamId': 'video-stream-$streamCount',
                  'audioTracks': <Object?>[],
                  'videoTracks': <Object?>[
                    <String, Object?>{
                      'id': 'video-track-$streamCount',
                      'label': 'video-track-$streamCount',
                      'kind': 'video',
                      'enabled': true,
                      'settings': <String, Object?>{},
                    },
                  ],
                };
              }
              if (hasAudio) {
                calls.add('getUserMedia:audio');
                return <String, Object?>{
                  'streamId': 'audio-stream-$streamCount',
                  'audioTracks': <Object?>[
                    <String, Object?>{
                      'id': 'audio-track-$streamCount',
                      'label': 'audio-track-$streamCount',
                      'kind': 'audio',
                      'enabled': true,
                      'settings': <String, Object?>{},
                    },
                  ],
                  'videoTracks': <Object?>[],
                };
              }
            }
            if (call.method == 'createLocalMediaStream') {
              streamCount += 1;
              calls.add('createLocalMediaStream');
              return <String, Object?>{'streamId': 'send-stream-$streamCount'};
            }
            if (call.method == 'streamDispose') {
              final args = Map<Object?, Object?>.from(call.arguments as Map);
              disposedStreams.add('${args['streamId']}');
              return null;
            }
            return null;
          },
        );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('FlutterWebRTC.Method'),
          null,
        );
  });

  test('opens video first and waits for notePicture before audio', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = WebrtcBabyCapture(native, clock: clock);
    addTearDown(() async {
      await capture.close();
      await native.close();
    });

    var cameraCallbacks = 0;
    final opening = capture.open(
      microphone: true,
      onCamera: () => cameraCallbacks += 1,
    );

    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(cameraCallbacks, 1);
    expect(capture.preview, isNotNull);
    expect(calls, ['getUserMedia:video']);
    expect(capture.current, isNull);

    capture.notePicture();
    final opened = await opening;
    expect(opened.videoTrackId, isNotNull);
    expect(opened.audioTrackId, isNotNull);
    expect(calls, [
      'getUserMedia:video',
      'createLocalMediaStream',
      'getUserMedia:audio',
    ]);
  });

  test('wakeAudio starts audio immediately without waiting for timeout', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = WebrtcBabyCapture(native, clock: clock);
    addTearDown(() async {
      await capture.close();
      await native.close();
    });

    final opening = capture.open(microphone: true, onCamera: () {});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, ['getUserMedia:video']);

    capture.wakeAudio();
    final opened = await opening;
    expect(opened.audioTrackId, isNotNull);
    expect(calls, [
      'getUserMedia:video',
      'createLocalMediaStream',
      'getUserMedia:audio',
    ]);
  });

  test('audio opens after defer timeout when no picture arrives', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = WebrtcBabyCapture(native, clock: clock);
    addTearDown(() async {
      await capture.close();
      await native.close();
    });

    final opening = capture.open(microphone: true, onCamera: () {});
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, ['getUserMedia:video']);

    clock.elapse(babyAudioDefer);
    final opened = await opening;
    expect(opened.audioTrackId, isNotNull);
    expect(calls, [
      'getUserMedia:video',
      'createLocalMediaStream',
      'getUserMedia:audio',
    ]);
  });

  test('aborting while waiting for picture skips audio and disposes video', () async {
    final clock = FakeClock();
    final native = FakeNative();
    final capture = WebrtcBabyCapture(native, clock: clock);
    addTearDown(() async {
      await capture.close();
      await native.close();
    });

    var wanted = true;
    final opening = capture.open(
      microphone: true,
      onCamera: () {},
      stillWanted: () => wanted,
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(calls, ['getUserMedia:video']);

    wanted = false;
    capture.wakeAudio();
    final opened = await opening;
    expect(opened.stream, isNull);
    expect(capture.preview, isNull);
    expect(capture.current, isNull);
    expect(calls, ['getUserMedia:video']);
    expect(disposedStreams, isNotEmpty);
  });
}
