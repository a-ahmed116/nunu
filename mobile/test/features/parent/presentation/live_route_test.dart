import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/router/app_router.dart';
import 'package:nunu/core/router/route_names.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/live_bloc.dart';
import 'package:nunu/features/parent/presentation/screens/live_page.dart';
import 'package:nunu/features/parent/presentation/screens/live_temp_view.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/domain/discovery_repository.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../parent_session_fake.dart';
import '../../../session_fakes.dart';

void main() {
  late FakeParentSession session;

  setUp(() async {
    await getIt.reset();
    session = FakeParentSession();
    getIt.registerSingleton<ParentSessionRepository>(session);
    getIt.registerSingleton<DiscoveryRepository>(FakeDiscovery());
    getIt.registerSingleton<NunuNative>(FakeNative());
    getIt.registerSingleton<Clock>(const SystemClock());
    getIt.registerSingleton<SettingsCubit>(SettingsCubit(_MemorySettings()));
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('live route shows status, stops alarm, and leaves when ended', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(780, 2000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    session.push(phase: ParentPhase.live, link: LinkState.live);
    final router = createRouter(initialLocation: RouteNames.parentLive);
    await tester.pumpWidget(
      BlocProvider.value(
        value: getIt<SettingsCubit>(),
        child: MaterialApp.router(
          locale: const Locale('ar'),
          theme: AppTheme.dark(),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('هادئ'), findsOneWidget);

    session.push(
      phase: ParentPhase.live,
      link: LinkState.lost,
      siren: true,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('إيقاف الإنذار'), findsOneWidget);
    await tester.tap(find.text('إيقاف الإنذار'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(session.alarmStops, 1);

    final bloc = tester.element(find.byType(LiveTempView)).read<LiveBloc>();
    session.push(
      phase: ParentPhase.ended,
      link: LinkState.live,
      reason: ParentEndReason.user,
    );
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(RoleView), findsOneWidget);
    expect(find.byType(LivePage), findsNothing);
    await tester.runAsync(() => bloc.close());
    expect(session.ended, greaterThan(0));
    expect(bloc.isClosed, isTrue);
  });
}

class _MemorySettings implements SettingsRepository {
  AppSettings current = AppSettings.defaults();

  @override
  Future<AppSettings> load() async => current;

  @override
  Future<void> save(AppSettings settings) async {
    current = settings;
  }
}
