import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/round_icon_button.dart';
import '../../../../core/widgets/scene_headline.dart';
import '../../../parent/presentation/widgets/connect_buttons.dart';
import '../../../parent/presentation/widgets/connect_scene_stage.dart';
import '../../../parent/presentation/widgets/fault_badge.dart';

enum CameraBlockedKind { camera, scan, network }

class CameraBlockedView extends StatelessWidget {
  const CameraBlockedView({
    super.key,
    required this.kind,
    required this.onBack,
    required this.onOpenSettings,
    required this.onRetry,
  });

  final CameraBlockedKind kind;
  final VoidCallback onBack;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final title = kind == CameraBlockedKind.network
        ? l10n.networkAccessOff
        : l10n.cameraBlockedTitle;
    final body = switch (kind) {
      CameraBlockedKind.camera => l10n.cameraBlockedBody,
      CameraBlockedKind.scan => l10n.cameraScanBlockedBody,
      CameraBlockedKind.network => l10n.networkAccessOffBody,
    };
    final glyph = kind == CameraBlockedKind.network
        ? NunuGlyph.wifiOff
        : NunuGlyph.cameraOff;
    return AlwaysDark(
      child: Material(
        color: AppColors.groundDark,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final reserve = connectBottomReserve(context, primary: true);
            final scale = ConnectSceneStage.scaleFor(
              constraints,
              reserve,
              textScale: MediaQuery.textScalerOf(context).scale(1),
              topInset: MediaQuery.paddingOf(context).top,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: ConnectSceneStage(
                    bottomReserve: reserve,
                    headline: SceneHeadline(
                      image: const AssetImage('assets/images/role-baby.png'),
                      title: title,
                      subtitle: body,
                      imageOpacity: 0.35,
                      overlay: FaultBadge(glyph: glyph, scale: scale),
                      sceneWidth: 300 * scale,
                    ),
                  ),
                ),
                const EdgeRim(state: EdgeRimState.attention),
                PositionedDirectional(
                  top: math.max(0, MediaQuery.paddingOf(context).top - 3),
                  start: 26,
                  child: RoundIconButton(
                    glyph: rtl ? NunuGlyph.arrowRight : NunuGlyph.arrowLeft,
                    semanticLabel: l10n.back,
                    onPressed: onBack,
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: ConnectButtons(
                    primaryLabel: l10n.openSettings,
                    onPrimary: onOpenSettings,
                    secondaryLabel: l10n.tryAgain,
                    onSecondary: onRetry,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
