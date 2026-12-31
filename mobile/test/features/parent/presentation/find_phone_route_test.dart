import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/router/app_router.dart';
import 'package:nunu/core/router/route_names.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/watch_screen.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_page.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/features/parent/presentation/screens/live_page.dart';
import 'package:nunu/features/parent/presentation/screens/scan_page.dart';
import 'package:nunu/features/session/data/discovery_repository_impl.dart';
import 'package:nunu/features/session/domain/discovery_repository.dart';
import 'package:nunu/features/session/domain/join_payload.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../parent_session_fake.dart';
import '../../../session_fakes.dart';

const _phone = NearbyPhone(
  id: 'baby-phone-id-0001',
  name: 'Baby',
  busy: false,
  addresses: ['192.168.1.8'],
  port: 17432,
);

void main() {
  late FakeParentSession session;
  late FakeDiscovery discovery;

  setUp(() async {
    await getIt.reset();
    session = FakeParentSession();
    discovery = FakeDiscovery();
    getIt.registerSingleton<ParentSessionRepository>(session);
    getIt.registerSingleton<DiscoveryRepository>(discovery);
    getIt.registerSingleton<NunuNative>(FakeNative());
    getIt.registerSingleton<Clock>(const SystemClock());
    getIt.registerSingleton<SettingsCubit>(SettingsCubit(_MemorySettings()));
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets(
    'list tap connecting live opens the live route and does not end',
    (tester) async {
      await _pump(tester, createRouter(initialLocation: RouteNames.parent));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      discovery.current = const [_phone];
      session.phonesNow.add(const [_phone]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('Baby'), findsOneWidget);

      await tester.tap(find.text('اتصال'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.text('جارٍ الاتصال'), findsOneWidget);

      session.setPhase(ParentPhase.live);
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect(find.byType(LivePage), findsOneWidget);
      expect(session.ended, 0);
    },
  );

  testWidgets('find to live keeps immersive bars and home restores them', (
    tester,
  ) async {
    final modes = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemChrome.setEnabledSystemUIMode') {
          modes.add(call.arguments as String);
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    final router = createRouter(initialLocation: RouteNames.parent);
    await _pump(tester, router);
    tester.view.physicalSize = const Size(780, 2000);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    discovery.current = const [_phone];
    session.phonesNow.add(const [_phone]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));

    await tester.tap(find.text('اتصال'));
    await tester.pump();
    session.setPhase(ParentPhase.live);
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(LivePage), findsOneWidget);
    expect(modes, isNotEmpty);
    expect(modes.last, 'SystemUiMode.immersiveSticky');

    router.go(RouteNames.role);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(LivePage), findsNothing);
    expect(modes.last, 'SystemUiMode.edgeToEdge');
  });

  testWidgets('a scanned code that arrives twice connects once', (
    tester,
  ) async {
    await getIt.reset();
    session = FakeParentSession();
    getIt.registerSingleton<ParentSessionRepository>(session);
    getIt.registerSingleton<DiscoveryRepository>(DiscoveryRepositoryImpl());
    getIt.registerSingleton<NunuNative>(FakeNative());

    final codes = StreamController<String>.broadcast();
    addTearDown(codes.close);
    final payload = buildJoinPayload(
      id: _phone.id,
      addresses: _phone.addresses,
      port: _phone.port,
      name: _phone.name,
    );
    final router = GoRouter(
      initialLocation: RouteNames.parentScan,
      routes: [
        ShellRoute(
          builder: (context, state, child) =>
              WatchScreen(child: FindPhoneScope(child: child)),
          routes: [
            GoRoute(
              path: RouteNames.parent,
              builder: (context, state) => const FindPhonePage(),
              routes: [
                GoRoute(
                  path: 'scan',
                  builder: (context, state) => ScanPage(
                    requestCamera: () async => true,
                    codes: codes.stream,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
    await _pump(tester, router);
    await tester.pump();
    codes.add('not-a-code');
    codes.add(payload);
    codes.add(payload);
    await tester.pump();
    await tester.pump();
    expect(session.connects, 1);
  });
}

Future<void> _pump(WidgetTester tester, GoRouter router) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    BlocProvider(
      create: (_) => SettingsCubit(_MemorySettings()),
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
