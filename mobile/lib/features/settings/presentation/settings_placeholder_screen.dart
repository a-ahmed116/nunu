import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/diagnostics/diagnostics_log.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/route_names.dart';

class SettingsPlaceholderScreen extends StatelessWidget {
  const SettingsPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PlaceholderScaffold(
      title: l10n.settings,
      onTitleLongPress: DiagnosticsLog.enabled
          ? () => context.push(RouteNames.diagnostics)
          : null,
    );
  }
}
