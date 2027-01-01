import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/router/app_router.dart';
import 'package:nunu/core/router/route_names.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/time/clock.dart';
import 'package:nunu/core/widgets/end_sheet.dart';
import 'package:nunu/core/widgets/primary_button.dart';
import 'package:nunu/core/widgets/secondary_button.dart';
import 'package:nunu/features/baby/domain/baby_session_repository.dart';
import 'package:nunu/features/baby/presentation/screens/baby_page.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/live_bloc.dart';
import 'package:nunu/features/parent/presentation/bloc/live_event.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_page.dart';
import 'package:nunu/features/parent/presentation/screens/live_view.dart';
import 'package:nunu/features/parent/presentation/widgets/live_log_sheet.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/domain/discovery_repository.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:nunu_native/nunu_native.dart';

import '../parent_session_fake.dart';
import '../session_fakes.dart';
import '../webrtc_channels.dart';

void main() {
  late FakeParentSession session;
  late _FakeBaby baby;

  setUp(() async {
    mockWebrtcChannels();
    await getIt.reset();
    session = FakeParentSession();
    baby = _FakeBaby();
    getIt.registerSingleton<ParentSessionRepository>(session);
    getIt.registerSingleton<DiscoveryRepository>(FakeDiscovery());
    getIt.registerSingleton<BabySessionRepository>(baby);
    getIt.registerSingleton<NunuNative>(FakeNative());
    getIt.registerSingleton<Clock>(const SystemClock());
    getIt.registerSingleton<SettingsCubit>(SettingsCubit(_MemorySettings()));
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('rooms open the right route', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = createRouter();
    await tester.pumpWidget(_app(router, const Locale('ar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(RoleView), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('هاتف الوالدين. شاهد واسمع طفلك'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(FindPhonePage), findsOneWidget);

    router.go(RouteNames.role);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.tap(find.bySemanticsLabel('هاتف الطفل. ضعه بجانب السرير'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(BabyPage), findsOneWidget);
  });

  testWidgets('keepWatching is the primary button', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        theme: AppTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: EndSheet(
          body: 'سيتوقف الصوت والصورة على هذا الهاتف',
          onConfirm: () {},
          onKeep: () {},
        ),
      ),
    );
    await tester.pump();
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).label,
      'متابعة المراقبة',
    );
    expect(
      tester.widget<SecondaryButton>(find.byType(SecondaryButton)).label,
      'إنهاء',
    );
  });

  testWidgets('the moon opens the night log', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    session.push(phase: ParentPhase.live, link: LinkState.live);
    final router = createRouter(initialLocation: RouteNames.parentLive);
    await tester.pumpWidget(_app(router, const Locale('ar')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    bloc.add(const LiveEvent.firstFrame());
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('سجل الليلة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    expect(find.byType(LiveLogSheet), findsOneWidget);
    await tester.runAsync(() => bloc.close());
  });
}

Widget _app(GoRouter router, Locale locale) {
  return BlocProvider.value(
    value: getIt<SettingsCubit>(),
    child: MaterialApp.router(
      locale: locale,
      theme: AppTheme.light(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ),
  );
}

class _FakeBaby implements BabySessionRepository {
  final _snapshots = StreamController<BabySessionSnapshot>.broadcast();
  BabySessionSnapshot _snapshot = BabySessionSnapshot.idle;

  @override
  Stream<BabySessionSnapshot> get snapshots => _snapshots.stream;

  @override
  BabySessionSnapshot get snapshot => _snapshot;

  @override
  Object? get previewStream => null;

  @override
  void notePicture() {}

  @override
  Future<void> start() async {
    _snapshot = const BabySessionSnapshot(
      running: true,
      watching: 0,
      held: 0,
      glow: false,
      nightOn: false,
      torchOn: false,
      port: 9,
      babyId: 'baby',
      qr: 'nunu://join?v=1&id=nunuBabyPhone01&a=192.168.1.8&p=17432&n=Baby',
    );
    _snapshots.add(_snapshot);
  }

  @override
  Future<void> retryMic() async {}

  @override
  Future<void> end() async {
    _snapshot = BabySessionSnapshot.idle;
  }

  @override
  void setDimmed(bool dimmed) {}

  @override
  void setInFront(bool inFront) {}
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
