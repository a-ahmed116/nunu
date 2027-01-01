import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import 'app.dart';
import 'core/di/injection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  await configureDependencies();
  runApp(const NunuApp());
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(() async {
      try {
        await WebRTC.initialize();
      } catch (_) {}
    }());
  });
}
