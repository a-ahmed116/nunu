import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void mockWebrtcChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('FlutterWebRTC.Method'),
    (call) async {
      if (call.method == 'createVideoRenderer') return {'textureId': 1};
      return null;
    },
  );
  for (final name in const ['FlutterWebRTC.Event', 'FlutterWebRTC/Texture1']) {
    messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
      return null;
    });
  }
}
