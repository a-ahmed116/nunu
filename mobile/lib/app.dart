import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/di/injection.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/router/app_router.dart';
import 'core/router/route_names.dart';
import 'core/widgets/edge_back_swipe.dart';
import 'core/theme/app_theme.dart';
import 'features/parent/data/local_parent_alerts.dart';
import 'features/parent/domain/parent_session_repository.dart';
import 'features/settings/domain/app_settings.dart';
import 'features/settings/presentation/bloc/settings_cubit.dart';

class NunuApp extends StatefulWidget {
  const NunuApp({super.key});

  @override
  State<NunuApp> createState() => _NunuAppState();
}

class _NunuAppState extends State<NunuApp> {
  late final _router = createRouter(initialLocation: RouteNames.role);

  @override
  void initState() {
    super.initState();
    getIt<LocalParentAlerts>().onTap = _openLive;
  }

  void _openLive() {
    if (getIt<ParentSessionRepository>().snapshot.phase != ParentPhase.live) {
      return;
    }
    _router.go(RouteNames.parentLive);
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: getIt<SettingsCubit>(),
      child: BlocBuilder<SettingsCubit, AppSettings>(
        builder: (context, settings) {
          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: switch (settings.theme) {
              ThemeChoice.light => ThemeMode.light,
              ThemeChoice.dark => ThemeMode.dark,
              ThemeChoice.auto => ThemeMode.system,
            },
            locale: _locale(settings.language),
            supportedLocales: AppLocalizations.supportedLocales,
            localeResolutionCallback: (locale, supported) {
              if (settings.language == LanguageChoice.en) {
                return const Locale('en');
              }
              if (settings.language == LanguageChoice.ar) {
                return const Locale('ar');
              }
              if (locale?.languageCode == 'en') return const Locale('en');
              return const Locale('ar');
            },
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            routerConfig: _router,
            builder: (context, child) => EdgeBackSwipe(
              router: _router,
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
      ),
    );
  }

  Locale? _locale(LanguageChoice language) {
    return switch (language) {
      LanguageChoice.en => const Locale('en'),
      LanguageChoice.ar => const Locale('ar'),
      LanguageChoice.system => null,
    };
  }
}
