import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/permissions/app_permissions.dart';
import 'baby_placeholder_screen.dart';

class BabyGate extends StatefulWidget {
  const BabyGate({super.key, this.requestMedia = requestBabyMedia});

  final Future<bool> Function() requestMedia;

  @override
  State<BabyGate> createState() => _BabyGateState();
}

class _BabyGateState extends State<BabyGate> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.requestMedia());
  }

  @override
  Widget build(BuildContext context) => const BabyPlaceholderScreen();
}
