import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nunu_native/nunu_native.dart';

import '../di/injection.dart';

class WatchScreen extends StatefulWidget {
  const WatchScreen({super.key, required this.child});

  final Widget child;

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  static var _open = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_enter());
  }

  Future<void> _enter() async {
    _open += 1;
    if (_open != 1) return;
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    try {
      await getIt<NunuNative>().setKeepScreenOn(true);
    } catch (_) {}
  }

  Future<void> _leave() async {
    _open -= 1;
    if (_open != 0) return;
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    try {
      final native = getIt<NunuNative>();
      await native.setKeepScreenOn(false);
      await native.setScreenBrightness(null);
    } catch (_) {}
  }

  @override
  void dispose() {
    unawaited(_leave());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
