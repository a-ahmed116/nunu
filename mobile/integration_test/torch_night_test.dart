import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('flash level and night change do not throw', (tester) async {
    await Permission.camera.request();
    await Permission.microphone.request();
    final native = MethodChannelNunuNative();
    final stream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': {
        'facingMode': 'environment',
        'width': 1280,
        'height': 720,
        'frameRate': 24,
      },
    });
    final video = stream.getVideoTracks().first;
    final audio = stream.getAudioTracks().first;
    await native.startAnalysis(
      videoTrackId: video.id!,
      audioTrackId: audio.id!,
    );
    final adjustable = await native.isTorchAdjustable();
    final flash = await native.setTorchLevel(1);
    final night = await native.setNightExposure(true);
    final flashAgain = await native.setTorchLevel(1);
    final off = await native.setTorchLevel(0);
    final day = await native.setNightExposure(false);
    // Values are printed for the report. Missing flash returns false and must not throw.
    // ignore: avoid_print
    print('torch adjustable $adjustable flash $flash night $night again $flashAgain off $off day $day');
    await native.stopAnalysis();
    await stream.dispose();
  });
}
