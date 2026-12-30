import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/baby/presentation/bloc/baby_state.dart';
import '../../features/baby/presentation/screens/baby_view.dart';
import '../../features/diagnostics/presentation/diagnostics_screen.dart';
import '../../features/parent/presentation/bloc/find_phone_state.dart';
import '../../features/parent/presentation/screens/find_phone_view.dart';
import '../../features/parent/presentation/screens/parent_placeholder_screen.dart';
import '../../features/parent/presentation/screens/scan_view.dart';
import '../../features/privacy/presentation/screens/privacy_view.dart';
import '../../features/role/presentation/screens/role_view.dart';
import '../../features/settings/domain/app_settings.dart';
import '../../features/settings/presentation/bloc/settings_cubit.dart';
import '../../features/settings/presentation/screens/settings_view.dart';
import '../../features/spike/spike_screen.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'route_names.dart';

Widget _roleView(BuildContext context) {
  return RoleView(
    onParent: () => context.push(RouteNames.parent),
    onBaby: () => context.push(RouteNames.baby),
    onLanguage: () {},
    onSettings: () => context.push(RouteNames.settings),
  );
}

GoRouter createRouter({String initialLocation = RouteNames.spike}) {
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
              return SettingsView(
                settings: settings,
                onLanguage: (_) {},
                onTheme: (_) {},
                onCry: (_) {},
                onMove: (_) {},
                onAutoNight: (_) {},
                onFloatingWindow: (_) {},
                onBack: () => context.pop(),
                onPrivacy: () => context.push(RouteNames.privacy),
              );
            },
          );
        },
      ),
      GoRoute(
        path: RouteNames.privacy,
        builder: (context, state) => PrivacyView(onBack: () => context.pop()),
      ),
      GoRoute(
        path: RouteNames.parent,
        builder: (context, state) => FindPhoneView(
          state: const FindPhoneState.searching(),
          onBack: () => context.pop(),
          onConnect: (_) {},
          onQr: () => context.push(RouteNames.parentScan),
          onRetry: () {},
          onOpenSettings: () {},
        ),
      ),
      GoRoute(
        path: RouteNames.parentScan,
        builder: (context, state) => ScanView(onBack: () => context.pop()),
      ),
      GoRoute(
        path: RouteNames.parentLive,
        builder: (context, state) => const ParentLivePlaceholderScreen(),
      ),
      GoRoute(
        path: RouteNames.baby,
        builder: (context, state) => BabyView(
          state: const BabyState(
            phase: BabyPhase.waiting,
            watcherCount: 0,
            timer: Duration.zero,
            glow: false,
          ),
          onBack: () => context.pop(),
          onQr: () {},
          onHideQr: () {},
          onEnd: () {},
          onTap: () {},
          onShowCamera: () {},
          onOpenSettings: () {},
          onRetry: () {},
        ),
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
    return Scaffold(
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
    );
  }
}
