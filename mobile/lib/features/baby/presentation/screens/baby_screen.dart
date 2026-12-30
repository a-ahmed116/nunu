import 'package:flutter/material.dart';

import '../bloc/baby_state.dart';
import 'baby_view.dart';

class BabyScreen extends StatefulWidget {
  const BabyScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  State<BabyScreen> createState() => _BabyScreenState();
}

class _BabyScreenState extends State<BabyScreen> {
  var _phase = BabyPhase.waiting;

  static const _state = BabyState(
    phase: BabyPhase.waiting,
    watcherCount: 0,
    timer: Duration.zero,
    glow: false,
  );

  @override
  Widget build(BuildContext context) {
    return BabyView(
      state: _state.copyWith(phase: _phase),
      payload:
          'nunu://join?v=1&id=nunuBabyPhone01&a=192.168.1.8&p=17432&n=Baby',
      onBack: widget.onBack,
      onQr: () => setState(() => _phase = BabyPhase.qr),
      onHideQr: () => setState(() => _phase = BabyPhase.waiting),
      onEnd: () => setState(() => _phase = BabyPhase.waiting),
      onShowCamera: () => setState(() => _phase = BabyPhase.live),
      onOpenSettings: () {},
      onRetry: () => setState(() => _phase = BabyPhase.waiting),
    );
  }
}
