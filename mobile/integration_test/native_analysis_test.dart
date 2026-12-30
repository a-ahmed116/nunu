import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
    final seen = <Map<Object?, Object?>>[];
    final sub = const EventChannel('nunu/native/events').receiveBroadcastStream().listen((raw) {
      if (raw is Map) seen.add(Map<Object?, Object?>.from(raw));
    });

    final first = await openAv();
    final video = first.getVideoTracks().first;
    final audio = first.getAudioTracks().first;
    await native.startAnalysis(videoTrackId: video.id!, audioTrackId: audio.id!);

    await waitFor(seen, 'luma');
    await waitFor(seen, 'motion');
    await waitFor(seen, 'loudness');
    final loud = lastOf(seen, 'loudness');
    debugPrint('loudness level ${loud['level']}');

    await native.setNightProcessing(true);
    final lumaBefore = countOf(seen, 'luma');
    await waitUntil(() => countOf(seen, 'luma') >= lumaBefore + 3);
    final nightLuma = seen.where((e) => e['type'] == 'luma').toList();
    for (final event in nightLuma.skip(lumaBefore)) {
      expect(event['frameErrors'], 0);
      debugPrint('night frameMs ${event['frameMs']} skipTemporal ${event['skipTemporal']}');
    }
    expect(countOf(seen, 'frameError'), 0);

    final second = await openVideo();
    final secondVideo = second.getVideoTracks().first;
    await native.moveAnalysisToVideoTrack(secondVideo.id!);
    final lumaAfterMove = countOf(seen, 'luma');
    final motionAfterMove = countOf(seen, 'motion');
    await waitUntil(() => countOf(seen, 'luma') > lumaAfterMove && countOf(seen, 'motion') > motionAfterMove);
    expect(countOf(seen, 'cameraStopped'), 0);

    expect(countOf(seen, 'cryUnavailable'), 0);
    await secondVideo.stop();
    await waitFor(seen, 'cameraStopped', timeout: const Duration(seconds: 8));

    await native.stopAnalysis();
    seen.clear();
    final again = await openAv();
    await native.startAnalysis(
      videoTrackId: again.getVideoTracks().first.id!,
      audioTrackId: again.getAudioTracks().first.id!,
    );
    await waitFor(seen, 'loudness');
    expect(countOf(seen, 'cryUnavailable'), 0);

    await native.stopAnalysis();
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

int countOf(List<Map<Object?, Object?>> seen, String type) {
  return seen.where((e) => e['type'] == type).length;
}

Map<Object?, Object?> lastOf(List<Map<Object?, Object?>> seen, String type) {
  return seen.lastWhere((e) => e['type'] == type);
}

Future<void> waitFor(
  List<Map<Object?, Object?>> seen,
  String type, {
  Duration timeout = const Duration(seconds: 8),
}) {
  return waitUntil(() => countOf(seen, type) > 0, timeout: timeout);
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
