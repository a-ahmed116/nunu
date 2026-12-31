import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../../core/widgets/video_surface.dart';
import '../bloc/live_state.dart';
import '../widgets/live_light_bar.dart';
import '../widgets/live_lost_lines.dart';
import '../widgets/live_moon.dart';
import '../widgets/live_panel.dart';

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
  final VoidCallback onSheetClose;
  final Widget? sheet;

  @override
  Widget build(BuildContext context) {
    return AlwaysDark(
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Material(color: AppColors.black, child: _LiveScreen(view: this)),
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
    final sheet = fault && !confirm ? null : view.sheet;
    final chrome = state.controlsVisible && sheet == null;
    final clean = !chrome && sheet == null;
    final veil = confirm
        ? 0.55
        : switch (state.status) {
            LiveStatus.lost || LiveStatus.cameraStopped => 0.68,
            LiveStatus.reconnecting || LiveStatus.videoPaused => 0.45,
            _ => 0.0,
          };
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: state.overlay == LiveOverlay.sheet
              ? view.onSheetClose
              : sheet != null
              ? null
              : view.onPictureTap,
          onVerticalDragEnd: sheet != null ||
                  fault ||
                  state.status == LiveStatus.reconnecting
              ? null
              : (details) {
                  if ((details.primaryVelocity ?? 0) < 0) {
                    view.onSheet();
                  }
                },
          child: Semantics(
            button: true,
            label: chrome ? null : l10n.showControls,
            child: VideoSurface(preview: view.video),
          ),
        ),
        if (veil > 0)
          IgnorePointer(
            child: ColoredBox(color: AppColors.veil.withValues(alpha: veil)),
          ),
        IgnorePointer(
          ignoring: !chrome,
          child: AnimatedOpacity(
            opacity: chrome ? 1 : 0,
            duration: fade,
            child: sheet == null ? _chrome(context) : const SizedBox.shrink(),
          ),
        ),
        if (clean && (fault || state.status == LiveStatus.crying))
          Positioned(
            left: 0,
            right: 0,
            bottom: 44 - 29 + bottomExtra(context),
            child: IgnorePointer(
              child: Center(
                child: SizedBox.square(
                  dimension: 58,
                  child: LiveMoon(state: state, level: view.level, radius: 26),
                ),
              ),
            ),
          ),
        if (sheet != null)
          Align(alignment: Alignment.bottomCenter, child: sheet),
      ],
    );
  }

  Widget _chrome(BuildContext context) {
    final state = view.state;
    final fault = liveFault(state.status);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (fault)
          Positioned(
            left: 40,
            right: 40,
            top: MediaQuery.sizeOf(context).height * 360 / designHeight,
            child: IgnorePointer(child: LiveLostLines(state: state)),
          ),
        PositionedDirectional(
          end: 24,
          top: designTop(context, 56),
          child: RoundIconButton(
            glyph: NunuGlyph.close,
            semanticLabel: AppLocalizations.of(context).close,
            onPressed: view.onClose,
            style: RoundIconStyle.panel,
          ),
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (liveLightBarVisible(state)) ...[
              Center(
                child: LiveLightBar(
                  level: state.torchLevel ?? 0.1,
                  onLevel: view.onFlashLevel ?? (_) {},
                ),
              ),
              const SizedBox(height: 18),
            ],
            LivePanel(
              state: state,
              level: view.level,
              onSound: view.onSound,
              onFlash: view.onFlash,
              onNight: view.onNight,
              onSheet: view.onSheet,
            ),
          ],
        ),
      ],
    );
  }
}
