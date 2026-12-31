import 'package:flutter/material.dart';

import '../../../../core/widgets/camera_blocked_view.dart';
import '../../domain/baby_session_repository.dart';
import '../bloc/baby_state.dart';
import 'baby_dim_view.dart';
import 'baby_live_view.dart';
import 'baby_no_mic_view.dart';
import 'baby_qr_view.dart';
import 'baby_waiting_view.dart';

class BabyView extends StatelessWidget {
  const BabyView({
    super.key,
    required this.state,
    required this.onBack,
    required this.onQr,
    required this.onHideQr,
    required this.onEnd,
    required this.onTap,
    required this.onShowCamera,
    required this.onOpenSettings,
    required this.onRetry,
    required this.onRetryMic,
    required this.onSkipMic,
    this.preview,
    this.cameraOk = true,
  });

  final BabyState state;
  final Widget? preview;
  final bool cameraOk;
  final VoidCallback onBack;
  final VoidCallback onQr;
  final VoidCallback onHideQr;
  final VoidCallback onEnd;
  final VoidCallback onTap;
  final VoidCallback onShowCamera;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;
  final VoidCallback onRetryMic;
  final VoidCallback onSkipMic;

  @override
  Widget build(BuildContext context) {
    return switch (state.phase) {
      BabyPhase.waiting => BabyWaitingView(
        onBack: onBack,
        onQr: onQr,
        preview: preview,
        cameraOk: cameraOk,
      ),
      BabyPhase.qr => Stack(
        fit: StackFit.expand,
        children: [
          ?preview,
          BabyQrView(qr: state.qr, onBack: onBack, onHide: onHideQr),
        ],
      ),
      BabyPhase.live => BabyLiveView(
        state: state,
        preview: preview,
        onEnd: onEnd,
        onTap: onTap,
      ),
      BabyPhase.dim => BabyDimView(state: state, onShowCamera: onShowCamera),
      BabyPhase.noMic => BabyNoMicView(
        refused: state.mic == BabyMic.refused,
        onBack: onBack,
        onOpenSettings: onOpenSettings,
        onRetry: onRetryMic,
        onSkip: onSkipMic,
      ),
      BabyPhase.blocked => CameraBlockedView(
        kind: CameraBlockedKind.camera,
        onBack: onBack,
        onOpenSettings: onOpenSettings,
        onRetry: onRetry,
      ),
    };
  }
}
