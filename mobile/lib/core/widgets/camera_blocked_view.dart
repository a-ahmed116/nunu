import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import 'connect_page.dart';
import 'edge_rim.dart';
import 'fault_badge.dart';
import 'nunu_icons.dart';
import 'scene_headline.dart';
import 'secondary_button.dart';
import 'primary_button.dart';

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
    return ConnectPage(
      rim: EdgeRimState.attention,
      onBack: onBack,
      headline: SceneHeadline(
        image: const AssetImage('assets/images/role-baby.png'),
        title: title,
        subtitle: body,
        imageOpacity: 0.35,
        overlay: FaultBadge(glyph: glyph),
        announce: true,
      ),
      primary: PrimaryButton(
        label: l10n.openSettings,
        onPressed: onOpenSettings,
      ),
      secondary: SecondaryButton(label: l10n.tryAgain, onPressed: onRetry),
    );
  }
}
