import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/secondary_button.dart';
import '../../../../core/widgets/video_surface.dart';
import '../bloc/live_state.dart';

class LiveTempView extends StatelessWidget {
  const LiveTempView({
    super.key,
    required this.state,
    required this.video,
    required this.onEnd,
    required this.onStopAlarm,
    required this.onKeep,
    this.inWindow = false,
    this.onSize,
  });

  final LiveState state;
  final Object? video;
  final VoidCallback onEnd;
  final VoidCallback onStopAlarm;
  final VoidCallback onKeep;
  final bool inWindow;
  final void Function(int width, int height)? onSize;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rim = _rim(state);
    if (inWindow) {
      return AlwaysDark(
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoSurface(stream: video, onSize: onSize),
            IgnorePointer(child: EdgeRim(state: rim)),
          ],
        ),
      );
    }
    return AlwaysDark(
      child: Material(
        color: AppColors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            VideoSurface(stream: video, onSize: onSize),
            Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(top: 56),
                child: Text(
                  _status(l10n, state.status),
                  style: AppTextStyles.status(AppColors.white),
                ),
              ),
            ),
            if (state.alarmOn)
              Align(
                alignment: Alignment.center,
                child: UnconstrainedBox(
                  child: SecondaryButton(
                    label: l10n.stopAlarm,
                    onPressed: onStopAlarm,
                    overCamera: true,
                  ),
                ),
              ),
            if (state.overlay == LiveOverlay.confirm)
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 48),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.endTitle,
                        style: AppTextStyles.status(AppColors.white),
                      ),
                      const SizedBox(height: 16),
                      UnconstrainedBox(
                        child: SecondaryButton(
                          label: l10n.endMonitoring,
                          onPressed: onEnd,
                          overCamera: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      UnconstrainedBox(
                        child: SecondaryButton(
                          label: l10n.keepWatching,
                          onPressed: onKeep,
                          overCamera: true,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 0, 24, 48),
                  child: UnconstrainedBox(
                    child: SecondaryButton(
                      label: l10n.end,
                      onPressed: onEnd,
                      overCamera: true,
                    ),
                  ),
                ),
              ),
            IgnorePointer(child: EdgeRim(state: rim)),
          ],
        ),
      ),
    );
  }
}

EdgeRimState _rim(LiveState state) {
  return switch (state.status) {
    LiveStatus.crying => EdgeRimState.crying,
    LiveStatus.lost ||
    LiveStatus.cameraStopped ||
    LiveStatus.microphoneStopped =>
      EdgeRimState.lost,
    LiveStatus.reconnecting => EdgeRimState.reconnecting,
    LiveStatus.quiet => EdgeRimState.quiet,
  };
}

String _status(AppLocalizations l10n, LiveStatus status) {
  return switch (status) {
    LiveStatus.quiet => l10n.quiet,
    LiveStatus.crying => l10n.crying,
    LiveStatus.reconnecting => l10n.reconnecting,
    LiveStatus.lost => l10n.lost,
    LiveStatus.cameraStopped => l10n.cameraStopped,
    LiveStatus.microphoneStopped => l10n.microphoneStopped,
  };
}
