import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../features/baby/presentation/screens/baby_page.dart';
import '../../features/diagnostics/presentation/diagnostics_screen.dart';
import '../../features/parent/presentation/screens/find_phone_page.dart';
import '../../features/parent/presentation/screens/live_page.dart';
import '../../features/parent/presentation/screens/scan_page.dart';
import '../../features/privacy/presentation/screens/privacy_view.dart';
import '../../features/role/presentation/screens/role_view.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../features/settings/presentation/bloc/settings_cubit.dart';
import '../../features/settings/presentation/screens/settings_view.dart';
import '../../features/spike/spike_screen.dart';
import '../diagnostics/diagnostics_log.dart';
import '../widgets/page_overlay.dart';
import 'route_names.dart';

Widget _themed(BuildContext context, Widget child) {
  return PageOverlay(
    darkGround: Theme.of(context).brightness == Brightness.dark,
    child: child,
  );
}

Widget _roleView(BuildContext context) {
  final cubit = context.read<SettingsCubit>();
  final language = Localizations.localeOf(context).languageCode;
  return _themed(
    context,
    RoleView(
      onParent: () => context.push(RouteNames.parent),
      onBaby: () => context.push(RouteNames.baby),
      onLanguage: () => cubit.setLanguage(
        language == 'ar' ? LanguageChoice.en : LanguageChoice.ar,
      ),
      onSettings: () => context.push(RouteNames.settings),
    ),
  );
}

GoRouter createRouter({String initialLocation = RouteNames.role}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(
        path: RouteNames.role,
        builder: (context, state) => _roleView(context),
      ),
      GoRoute(
        path: RouteNames.settings,
        builder: (context, state) {
          return BlocBuilder<SettingsCubit, AppSettings>(
            builder: (context, settings) {
              final cubit = context.read<SettingsCubit>();
              return _themed(
                context,
                SettingsView(
                  settings: settings,
                  onLanguage: cubit.setLanguage,
                  onTheme: cubit.setTheme,
                  onCry: cubit.setCry,
                  onMove: cubit.setMove,
                  onAutoNight: cubit.setAutoNight,
                  onFloatingWindow: cubit.setFloatingWindow,
                  onBack: () => context.pop(),
                  onPrivacy: () => context.push(RouteNames.privacy),
                  onTitleLongPress:
                      DiagnosticsLog.enabled || kDebugMode
                      ? () => context.push(RouteNames.diagnostics)
                      : null,
                ),
              );
            },
          );
        },
      ),
      GoRoute(
        path: RouteNames.privacy,
        builder: (context, state) => _themed(
          context,
          PrivacyView(onBack: () => context.pop()),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => FindPhoneScope(child: child),
        routes: [
          GoRoute(
            path: RouteNames.parent,
            builder: (context, state) => const FindPhonePage(),
            routes: [
              GoRoute(
                path: 'scan',
                builder: (context, state) => const ScanPage(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: RouteNames.parentLive,
        builder: (context, state) => const LivePage(),
      ),
      GoRoute(
        path: RouteNames.baby,
        builder: (context, state) => const BabyPage(),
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
    errorBuilder: (context, state) => _roleView(context),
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
    return PageOverlay(
      darkGround: Theme.of(context).brightness == Brightness.dark,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.all(24),
            child: GestureDetector(
              onLongPress: onTitleLongPress,
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
