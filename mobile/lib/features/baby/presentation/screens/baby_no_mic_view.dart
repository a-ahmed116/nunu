import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/widgets/blocked_page.dart';
import '../../../../core/widgets/house/moon_face.dart';

class BabyNoMicView extends StatelessWidget {
  const BabyNoMicView({
    super.key,
    required this.refused,
    required this.onBack,
    required this.onOpenSettings,
    required this.onRetry,
    required this.onSkip,
  });

  final bool refused;
  final VoidCallback onBack;
  final VoidCallback onOpenSettings;
  final VoidCallback onRetry;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlockedPage(
      mood: MoonMood.sad,
      prop: MoonProp.earmuffs,
      title: refused ? l10n.micOffTitle : l10n.micNotWorkingTitle,
      body: refused ? l10n.micOffBody : l10n.micNotWorkingBody,
      primaryLabel: refused ? l10n.openSettings : l10n.tryAgain,
      onPrimary: refused ? onOpenSettings : onRetry,
      secondaryLabel: l10n.skip,
      onSecondary: onSkip,
      onBack: onBack,
    );
  }
}
