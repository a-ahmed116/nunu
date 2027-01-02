import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/widgets/video_surface.dart';

void main() {
  testWidgets('early surface initializes renderer without null setSrcObject', (
    tester,
  ) async {
    final calls = <String>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('FlutterWebRTC.Method'),
      (call) async {
        calls.add(call.method);
        if (call.method == 'createVideoRenderer') return {'textureId': 1};
        return null;
      },
    );
    for (final name in const ['FlutterWebRTC.Event', 'FlutterWebRTC/Texture1']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (call) async {
        return null;
      });
    }
    addTearDown(() {
      messenger.setMockMethodCallHandler(
        const MethodChannel('FlutterWebRTC.Method'),
        null,
      );
      for (final name in const [
        'FlutterWebRTC.Event',
        'FlutterWebRTC/Texture1',
      ]) {
        messenger.setMockMethodCallHandler(MethodChannel(name), null);
      }
    });

    await tester.pumpWidget(
      const MaterialApp(home: VideoSurface(early: true)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    expect(calls, contains('createVideoRenderer'));
    expect(calls, isNot(contains('videoRendererSetSrcObject')));
  });
}
