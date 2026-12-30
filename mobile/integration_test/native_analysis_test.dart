import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('native analysis reads camera and microphone tracks', (tester) async {
    await Permission.camera.request();
    await Permission.microphone.request();

    final native = MethodChannelNunuNative();
    final seen = <NativeEvent>[];
    final sub = native.events.listen(seen.add);
    final renderer = RTCVideoRenderer();
    await renderer.initialize();

    final first = await openAv();
    renderer.srcObject = first;
    await tester.pump(const Duration(milliseconds: 200));
    final video = first.getVideoTracks().first;
    final audio = first.getAudioTracks().first;
    await native.startAnalysis(videoTrackId: video.id!, audioTrackId: audio.id!);

    await waitFor(seen, (e) => e is LumaMeasured);
    await waitFor(seen, (e) => e is MotionMeasured);
    await waitFor(seen, (e) => e is LoudnessMeasured);
    final loud = seen.whereType<LoudnessMeasured>().last;
    debugPrint('loudness level ${loud.level}');

    await native.setNightProcessing(true);
    final lumaBefore = seen.whereType<LumaMeasured>().length;
    await waitUntil(() => seen.whereType<LumaMeasured>().length >= lumaBefore + 3);
    for (final event in seen.whereType<LumaMeasured>().skip(lumaBefore)) {
      expect(event.frameErrors ?? 0, 0);
      debugPrint('night frameMs ${event.frameMs} skipTemporal ${event.skipTemporal}');
    }

    final second = await openVideo();
    renderer.srcObject = second;
    await tester.pump(const Duration(milliseconds: 200));
    final secondVideo = second.getVideoTracks().first;
    await native.moveAnalysisToVideoTrack(secondVideo.id!);
    final lumaAfterMove = seen.whereType<LumaMeasured>().length;
    final motionAfterMove = seen.whereType<MotionMeasured>().length;
    await waitUntil(
      () =>
          seen.whereType<LumaMeasured>().length > lumaAfterMove &&
          seen.whereType<MotionMeasured>().length > motionAfterMove,
    );
    expect(seen.whereType<CameraFramesStopped>(), isEmpty);

    expect(seen.whereType<CryDetectorUnavailable>(), isEmpty);
    await secondVideo.stop();
    await waitFor(
      seen,
      (e) => e is CameraFramesStopped,
      timeout: const Duration(seconds: 8),
    );

    await native.stopAnalysis();
    seen.clear();
    final again = await openAv();
    renderer.srcObject = again;
    await tester.pump(const Duration(milliseconds: 200));
    await native.startAnalysis(
      videoTrackId: again.getVideoTracks().first.id!,
      audioTrackId: again.getAudioTracks().first.id!,
    );
    await waitFor(seen, (e) => e is LoudnessMeasured);
    expect(seen.whereType<CryDetectorUnavailable>(), isEmpty);

    await native.stopAnalysis();
    renderer.srcObject = null;
    await renderer.dispose();
    await first.dispose();
    await second.dispose();
    await again.dispose();
    await sub.cancel();
  });
}

Future<MediaStream> openAv() {
  return navigator.mediaDevices.getUserMedia({
    'audio': {
      'echoCancellation': false,
      'noiseSuppression': false,
      'autoGainControl': true,
    },
    'video': {
      'facingMode': 'environment',
      'width': 1280,
      'height': 720,
      'frameRate': 24,
    },
  });
}

Future<MediaStream> openVideo() {
  return navigator.mediaDevices.getUserMedia({
    'audio': false,
    'video': {
      'facingMode': 'environment',
      'width': 1280,
      'height': 720,
      'frameRate': 24,
    },
  });
}

Future<void> waitFor(
  List<NativeEvent> seen,
  bool Function(NativeEvent event) match, {
  Duration timeout = const Duration(seconds: 8),
}) {
  return waitUntil(() => seen.any(match), timeout: timeout);
}

Future<void> waitUntil(
  bool Function() ok, {
  Duration timeout = const Duration(seconds: 8),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (ok()) return;
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
  fail('timeout waiting for analysis events');
}
