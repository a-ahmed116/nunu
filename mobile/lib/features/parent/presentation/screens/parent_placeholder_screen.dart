import 'package:flutter/material.dart';

import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/router/app_router.dart';

class ParentPlaceholderScreen extends StatelessWidget {
  const ParentPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScaffold(title: l10n.searchingTitle);
  }
}

class ParentScanPlaceholderScreen extends StatelessWidget {
  const ParentScanPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScaffold(title: l10n.scanTitle);
  }
}

class ParentLivePlaceholderScreen extends StatelessWidget {
  const ParentLivePlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScaffold(title: l10n.quiet);
  }
}
