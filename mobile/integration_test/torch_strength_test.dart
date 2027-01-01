import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nunu/features/baby/data/webrtc_baby_capture.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('flash strength stays on the camera request', (tester) async {
    await Permission.camera.request();
    final native = MethodChannelNunuNative();
    final capture = WebrtcBabyCapture(native);
    await capture.open(microphone: false);
    await Future<void>.delayed(const Duration(seconds: 2));

    expect(await native.isTorchAdjustable(), isTrue);

    expect(await native.setTorchLevel(0.1), isTrue);
    // ignore: avoid_print
    print('TORCH_HOLD 0.1');
    await Future<void>.delayed(const Duration(seconds: 2));

    expect(await native.setTorchLevel(1.0), isTrue);
    // ignore: avoid_print
    print('TORCH_HOLD 1.0');
    await Future<void>.delayed(const Duration(seconds: 2));

    expect(await native.setTorchLevel(0), isTrue);
    // ignore: avoid_print
    print('TORCH_HOLD_OFF');
    await Future<void>.delayed(const Duration(seconds: 2));

    expect(await native.setTorchLevel(1.0), isTrue);
    expect(await native.setNightExposure(true), isTrue);
    // ignore: avoid_print
    print('TORCH_HOLD night');
    await Future<void>.delayed(const Duration(seconds: 2));

    await native.setTorchLevel(0);
    await native.setNightExposure(false);
    await capture.close();
  });
}
