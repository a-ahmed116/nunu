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
import '../widgets/watch_screen.dart';
import 'route_names.dart';

Widget _themed(BuildContext context, Widget child) {
  return PageOverlay(
    darkGround: Theme.of(context).brightness == Brightness.dark,
    child: child,
  );
}

MaterialPage<void> _page(GoRouterState state, Widget child) {
  return MaterialPage<void>(key: state.pageKey, child: child);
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
        pageBuilder: (context, state) => _page(state, _roleView(context)),
        routes: [
          GoRoute(
            path: 'settings',
            pageBuilder: (context, state) => _page(
              state,
              BlocBuilder<SettingsCubit, AppSettings>(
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
              ),
            ),
          ),
          GoRoute(
            path: 'privacy',
            pageBuilder: (context, state) => _page(
              state,
              _themed(context, PrivacyView(onBack: () => context.pop())),
            ),
          ),
          ShellRoute(
            pageBuilder: (context, state, child) =>
                _page(state, WatchScreen(child: FindPhoneScope(child: child))),
            routes: [
              GoRoute(
                path: 'parent',
                pageBuilder: (context, state) =>
                    _page(state, const FindPhonePage()),
                routes: [
                  GoRoute(
                    path: 'scan',
                    pageBuilder: (context, state) =>
                        _page(state, const ScanPage()),
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: 'parent/live',
            pageBuilder: (context, state) => _page(state, const LivePage()),
          ),
          GoRoute(
            path: 'baby',
            pageBuilder: (context, state) => _page(state, const BabyPage()),
          ),
          GoRoute(
            path: 'spike',
            pageBuilder: (context, state) => _page(state, const SpikeScreen()),
          ),
          GoRoute(
            path: 'diagnostics',
            pageBuilder: (context, state) =>
                _page(state, const DiagnosticsScreen()),
          ),
        ],
      ),
    ],
    errorPageBuilder: (context, state) => _page(state, _roleView(context)),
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
