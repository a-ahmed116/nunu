import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/widgets/connect_page.dart';
import '../../../../core/widgets/edge_rim.dart';
import '../../../../core/widgets/scene_headline.dart';
import '../../../../core/widgets/secondary_button.dart';

class BabyWaitingView extends StatelessWidget {
  const BabyWaitingView({super.key, required this.onBack, required this.onQr});

  final VoidCallback onBack;
  final VoidCallback onQr;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return ConnectPage(
      rim: EdgeRimState.waiting,
      onBack: onBack,
      headline: SceneHeadline(
        image: const AssetImage('assets/images/role-baby.png'),
        title: l10n.ready,
        subtitle: l10n.babyWaitingBody,
      ),
      secondary: SecondaryButton(label: l10n.qrCode, onPressed: onQr),
    );
  }
}
