import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/baby/presentation/screens/baby_placeholder_screen.dart';
import '../../features/diagnostics/presentation/diagnostics_screen.dart';
import '../../features/parent/presentation/screens/parent_placeholder_screen.dart';
import '../../features/privacy/presentation/privacy_placeholder_screen.dart';
import '../../features/role/presentation/role_placeholder_screen.dart';
import '../../features/settings/presentation/settings_placeholder_screen.dart';
import '../../features/spike/spike_screen.dart';
import 'route_names.dart';

GoRouter createRouter() {
  return GoRouter(
    initialLocation: RouteNames.spike,
    routes: [
      GoRoute(
        path: RouteNames.role,
        builder: (context, state) => const RolePlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.settings,
        builder: (context, state) => const SettingsPlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.privacy,
        builder: (context, state) => const PrivacyPlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.parent,
        builder: (context, state) => const ParentPlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.parentScan,
        builder: (context, state) => const ParentScanPlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.parentLive,
        builder: (context, state) => const ParentLivePlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.baby,
        builder: (context, state) => const BabyPlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.spike,
        builder: (context, state) => const SpikeScreen(),
      ),
      GoRoute(
        path: RouteNames.diagnostics,
        builder: (context, state) => const DiagnosticsScreen(),
      ),
    ],
    errorBuilder: (context, state) => const RolePlaceholderScreen(),
  );
}

class PlaceholderScaffold extends StatelessWidget {
  const PlaceholderScaffold({
    super.key,
    required this.title,
    this.onTitleLongPress,
  });

  final String title;
  final VoidCallback? onTitleLongPress;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(24),
          child: GestureDetector(
            onLongPress: onTitleLongPress,
            child: Text(title, style: Theme.of(context).textTheme.headlineMedium),
          ),
        ),
      ),
    );
  }
}
