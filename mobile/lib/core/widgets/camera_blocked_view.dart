import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';
import 'blocked_page.dart';
import 'house/moon_face.dart';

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
    final network = kind == CameraBlockedKind.network;
    return BlockedPage(
      mood: MoonMood.asleep,
      prop: network ? MoonProp.networkMask : MoonProp.cameraMask,
      title: network ? l10n.networkAccessOff : l10n.cameraBlockedTitle,
      body: network ? l10n.networkAccessOffBody : l10n.cameraScanBlockedBody,
      primaryLabel: l10n.openSettings,
      onPrimary: onOpenSettings,
      secondaryLabel: l10n.tryAgain,
      onSecondary: onRetry,
      onBack: onBack,
    );
  }
}
