import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/video_surface.dart';
import '../bloc/live_state.dart';
import '../widgets/live_light_bar.dart';
import 'live_chrome.dart';

class LiveView extends StatelessWidget {
  const LiveView({
    super.key,
    required this.state,
    required this.level,
    required this.video,
    required this.onPictureTap,
    required this.onSound,
    required this.onFlash,
    this.onFlashLevel,
    required this.onNight,
    required this.onSheet,
    required this.onClose,
    required this.onStopAlarm,
    required this.onSheetClose,
    this.sheet,
  });

  final LiveState state;
  final ValueListenable<double> level;
  final Widget video;
  final VoidCallback onPictureTap;
  final VoidCallback onSound;
  final VoidCallback onFlash;
  final ValueChanged<double>? onFlashLevel;
  final VoidCallback onNight;
  final VoidCallback onSheet;
  final VoidCallback onClose;
  final VoidCallback onStopAlarm;
  final VoidCallback onSheetClose;
  final Widget? sheet;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final scaler = scale > 1.3
        ? const TextScaler.linear(1.3)
        : MediaQuery.textScalerOf(context);
    return AlwaysDark(
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: scaler),
        child: Material(
          color: AppColors.black,
          child: _LiveScreen(view: this),
        ),
      ),
    );
  }
}

class _LiveScreen extends StatelessWidget {
  const _LiveScreen({required this.view});

  final LiveView view;

  @override
  Widget build(BuildContext context) {
    final state = view.state;
    final l10n = AppLocalizations.of(context);
    final fault = liveFault(state.status);
    final confirm = state.overlay == LiveOverlay.confirm;
    final showFault = state.alarmOn || (fault && !confirm);
    final sheet = showFault ? null : view.sheet;
    final chrome = (state.controlsVisible || showFault) && sheet == null;
    final clean = !chrome && sheet == null;
    final showRim = !clean || state.status == LiveStatus.crying || fault;
    final pictureDim = switch (state.status) {
      LiveStatus.lost ||
      LiveStatus.cameraStopped ||
      LiveStatus.microphoneStopped ||
      LiveStatus.videoPaused => 0.75,
      LiveStatus.reconnecting => 0.45,
      _ => 0.0,
    };
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final reconnecting = state.status == LiveStatus.reconnecting;
    final showPill = chrome && liveLightBarVisible(state);
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: state.alarmOn
              ? null
              : state.overlay == LiveOverlay.sheet
              ? view.onSheetClose
              : sheet != null
              ? null
              : view.onPictureTap,
          child: Semantics(
            button: true,
            label: chrome ? null : l10n.showControls,
            child: VideoSurface(preview: view.video),
          ),
        ),
        if (pictureDim > 0)
          IgnorePointer(
            child: ColoredBox(
              color: Colors.black.withValues(alpha: pictureDim),
            ),
          ),
        if (!clean) const IgnorePointer(child: LiveScrims()),
        IgnorePointer(
          ignoring: !chrome && sheet == null,
          child: AnimatedOpacity(
            opacity: chrome || sheet != null ? 1 : 0,
            duration: fade,
            child: Stack(
              fit: StackFit.expand,
              children: [
                LiveStatusRow(state: state),
                LiveCloseButton(onPressed: confirm ? null : view.onClose),
                if (showFault)
                  LiveFaultBar(state: state, onStopAlarm: view.onStopAlarm)
                else if (sheet == null) ...[
                  IgnorePointer(
                    ignoring: reconnecting,
                    child: Opacity(
                      opacity: reconnecting ? 0.4 : 1,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          LiveHandle(
                            unseen: state.unseenEvents,
                            onOpen: view.onSheet,
                            raised: showPill,
                          ),
                          if (showPill)
                            LiveLightBar(
                              level: state.torchLevel ?? 0.1,
                              onLevel: view.onFlashLevel ?? (_) {},
                            ),
                          LiveControls(
                            state: state,
                            onSound: view.onSound,
                            onFlash: view.onFlash,
                            onNight: view.onNight,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (confirm) const ColoredBox(color: Color(0x80000000)),
        if (showRim) EdgeRim(state: _rim(state), soundLevel: view.level),
        if (sheet != null)
          Align(alignment: Alignment.bottomCenter, child: sheet),
      ],
    );
  }

  EdgeRimState _rim(LiveState state) {
    if (liveFault(state.status)) return EdgeRimState.lost;
    if (state.status == LiveStatus.reconnecting) {
      return EdgeRimState.reconnecting;
    }
    if (state.status == LiveStatus.crying) return EdgeRimState.crying;
    if (!state.pictureShown) return EdgeRimState.reconnecting;
    return EdgeRimState.quiet;
  }
}
