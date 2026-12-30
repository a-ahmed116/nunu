import 'dart:async';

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
    DateTime? firstLumaAt;
    DateTime? firstLoudAt;
    final sub = native.events.listen((event) {
      seen.add(event);
      firstLumaAt ??= event is LumaMeasured ? DateTime.now() : null;
      firstLoudAt ??= event is LoudnessMeasured ? DateTime.now() : null;
    });
    final renderer = RTCVideoRenderer();
    await renderer.initialize();

    final stream = await openAv();
    final video = stream.getVideoTracks().first;
    final audio = stream.getAudioTracks().first;
    final trackId = video.id;
    var link = await connect(stream, renderer);
    final connectedAt = DateTime.now();

    await native.startAnalysis(videoTrackId: video.id!, audioTrackId: audio.id!);
    final analysisAt = DateTime.now();
    await waitFor(seen, (e) => e is LumaMeasured);
    await waitFor(seen, (e) => e is MotionMeasured);
    await waitFor(seen, (e) => e is LoudnessMeasured);
    final loud = seen.whereType<LoudnessMeasured>().last;
    debugPrint('connection up before analysis ${analysisAt.difference(connectedAt).inMilliseconds} ms');
    debugPrint('first luma ${firstLumaAt!.difference(analysisAt).inMilliseconds} ms after startAnalysis');
    debugPrint('first loudness ${firstLoudAt!.difference(analysisAt).inMilliseconds} ms after startAnalysis');
    debugPrint('loudness level ${loud.level}');

    await Future<void>.delayed(const Duration(seconds: 4));
    final beforeEvents = seen.whereType<LumaMeasured>().toList();
    final before = beforeEvents.last.mean;
    debugPrint('luma before night $before count ${beforeEvents.length}');
    for (final event in beforeEvents) {
      debugPrint('pre-night luma ${event.mean}');
    }
    final fpsBefore = await senderFps(link.local);
    debugPrint('sender fps before night $fpsBefore');

    await native.setNightProcessing(true);
    final exposureOn = await native.setNightExposure(true);
    debugPrint('setNightExposure(true) $exposureOn');
    expect(exposureOn, isTrue);
    expect(video.id, trackId);
    final lumaAfterSwitch = seen.whereType<LumaMeasured>().length;
    await waitUntil(
      () =>
          seen.whereType<LumaMeasured>().length > lumaAfterSwitch &&
          (seen.whereType<LumaMeasured>().last.mean - before).abs() <= 10,
      timeout: const Duration(seconds: 8),
    );
    debugPrint('luma after exposure settle ${seen.whereType<LumaMeasured>().last.mean}');

    final nightStart = DateTime.now();
    final lumaAtNight = seen.whereType<LumaMeasured>().length;
    await waitUntil(
      () => DateTime.now().difference(nightStart) >= const Duration(seconds: 10) &&
          seen.whereType<LumaMeasured>().length > lumaAtNight,
      timeout: const Duration(seconds: 16),
    );
    final nightLuma = seen.whereType<LumaMeasured>().skip(lumaAtNight).toList();
    debugPrint('night luma count ${nightLuma.length}');
    for (final event in nightLuma) {
      debugPrint('night luma ${event.mean} frameMs ${event.frameMs}');
      expect((event.mean - before).abs() <= 10, isTrue);
      expect(event.frameErrors ?? 0, 0);
    }
    expect(video.id, trackId);
    expect(seen.whereType<CameraFramesStopped>(), isEmpty);

    final fpsNight = await senderFps(link.local);
    debugPrint('sender fps night $fpsNight');
    expect(fpsNight, greaterThan(6));
    expect(fpsNight, lessThan(15));

    final exposureOff = await native.setNightExposure(false);
    debugPrint('setNightExposure(false) $exposureOff');
    expect(exposureOff, isTrue);
    await native.setNightProcessing(false);
    await Future<void>.delayed(const Duration(seconds: 2));
    final fpsAfter = await senderFps(link.local);
    debugPrint('sender fps after night $fpsAfter');
    expect(fpsAfter, greaterThan(16));
    expect(video.id, trackId);
    expect(seen.whereType<CameraFramesStopped>(), isEmpty);
    expect(seen.whereType<MicSamplesStopped>(), isEmpty);

    expect(seen.whereType<CryDetectorUnavailable>(), isEmpty);
    await video.stop();
    await waitFor(
      seen,
      (e) => e is CameraFramesStopped,
      timeout: const Duration(seconds: 8),
    );
    expect(seen.whereType<MicSamplesStopped>(), isEmpty);

    await native.stopAnalysis();
    await link.close();
    await stream.dispose();
    seen.clear();
    firstLumaAt = null;
    firstLoudAt = null;

    final again = await openAv();
    link = await connect(again, renderer);
    await native.startAnalysis(
      videoTrackId: again.getVideoTracks().first.id!,
      audioTrackId: again.getAudioTracks().first.id!,
    );
    await waitFor(seen, (e) => e is LoudnessMeasured);
    expect(seen.whereType<CryDetectorUnavailable>(), isEmpty);
    expect(seen.whereType<MicSamplesStopped>(), isEmpty);

    await native.stopAnalysis();
    renderer.srcObject = null;
    await renderer.dispose();
    await link.close();
    await again.dispose();
    await sub.cancel();
  });
}

class Loop {
  Loop(this.local, this.remote);
  final RTCPeerConnection local;
  final RTCPeerConnection remote;

  Future<void> close() async {
    await local.close();
    await remote.close();
  }
}

Future<Loop> connect(MediaStream send, RTCVideoRenderer renderer) async {
  final config = {
    'iceServers': <Map<String, Object>>[],
    'sdpSemantics': 'unified-plan',
  };
  final local = await createPeerConnection(config);
  final remote = await createPeerConnection(config);
  final loop = Loop(local, remote);
  final gotRemote = Completer<void>();
  final connected = Completer<void>();
  remote.onTrack = (event) {
    if (event.streams.isEmpty) return;
    renderer.srcObject = event.streams.first;
    if (!gotRemote.isCompleted) gotRemote.complete();
  };
  void markUp(RTCPeerConnectionState state) {
    if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected &&
        !connected.isCompleted) {
      connected.complete();
    }
  }

  local.onConnectionState = markUp;
  remote.onConnectionState = markUp;
  local.onIceCandidate = (candidate) {
    if (candidate.candidate != null) remote.addCandidate(candidate);
  };
  remote.onIceCandidate = (candidate) {
    if (candidate.candidate != null) local.addCandidate(candidate);
  };
  for (final track in send.getTracks()) {
    await local.addTrack(track, send);
  }
  final offer = await local.createOffer();
  await local.setLocalDescription(offer);
  await remote.setRemoteDescription(offer);
  final answer = await remote.createAnswer();
  await remote.setLocalDescription(answer);
  await local.setRemoteDescription(answer);
  await gotRemote.future.timeout(const Duration(seconds: 15));
  await connected.future.timeout(const Duration(seconds: 15));
  return loop;
}

Future<double> senderFps(RTCPeerConnection local) async {
  int? first;
  final started = DateTime.now();
  final end = started.add(const Duration(seconds: 5));
  int? last;
  while (DateTime.now().isBefore(end)) {
    last = await framesSent(local) ?? last;
    first ??= last;
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
  last = await framesSent(local) ?? last;
  if (first == null || last == null) {
    fail('no outbound video framesSent');
  }
  final seconds = DateTime.now().difference(started).inMilliseconds / 1000.0;
  final fps = (last - first) / seconds;
  debugPrint('framesSent $first -> $last in ${seconds.toStringAsFixed(2)} s');
  return fps;
}

Future<int?> framesSent(RTCPeerConnection local) async {
  final reports = await local.getStats();
  for (final report in reports) {
    final kind = '${report.values['kind'] ?? report.values['mediaType'] ?? ''}';
    if (report.type == 'outbound-rtp' && kind == 'video') {
      final sent = report.values['framesSent'];
      if (sent is num) return sent.toInt();
    }
  }
  return null;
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
