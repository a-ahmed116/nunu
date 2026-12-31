import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/widgets/connect_page.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/fault_badge.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/scene_headline.dart';
import '../../../../core/widgets/secondary_button.dart';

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
    return ConnectPage(
      rim: EdgeRimState.attention,
      onBack: onBack,
      headline: SceneHeadline(
        image: const AssetImage('assets/images/role-baby.png'),
        title: refused ? l10n.micOffTitle : l10n.micNotWorkingTitle,
        subtitle: refused ? l10n.micOffBody : l10n.micNotWorkingBody,
        imageOpacity: 0.35,
        overlay: const FaultBadge(glyph: NunuGlyph.micOff),
        announce: true,
      ),
      primary: PrimaryButton(
        label: refused ? l10n.openSettings : l10n.tryAgain,
        onPressed: refused ? onOpenSettings : onRetry,
      ),
      secondary: SecondaryButton(label: l10n.skip, onPressed: onSkip),
    );
  }
}
