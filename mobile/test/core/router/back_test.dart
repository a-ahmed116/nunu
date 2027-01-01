import 'dart:async';

import 'package:flutter/foundation.dart';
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
import 'package:nunu/core/widgets/edge_back_swipe.dart';
import 'package:nunu/core/widgets/end_sheet.dart';
import 'package:nunu/features/baby/domain/baby_session_repository.dart';
import 'package:nunu/features/baby/presentation/screens/baby_dim_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_live_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_qr_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_waiting_view.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_page.dart';
import 'package:nunu/features/parent/presentation/screens/live_page.dart';
import 'package:nunu/features/privacy/presentation/screens/privacy_view.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/domain/discovery_repository.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:nunu/features/settings/presentation/screens/settings_view.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../fake_clock.dart';
import '../../parent_session_fake.dart';
import '../../session_fakes.dart';
import '../../webrtc_channels.dart';

void main() {
  late FakeParentSession session;
  late _FakeBaby baby;
  late FakeClock clock;

  setUp(() async {
    mockWebrtcChannels();
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await getIt.reset();
    session = FakeParentSession();
    baby = _FakeBaby();
    clock = FakeClock();
    getIt.registerSingleton<ParentSessionRepository>(session);
    getIt.registerSingleton<DiscoveryRepository>(FakeDiscovery());
    getIt.registerSingleton<BabySessionRepository>(baby);
    getIt.registerSingleton<NunuNative>(FakeNative());
    getIt.registerSingleton<Clock>(clock);
    getIt.registerSingleton<SettingsCubit>(SettingsCubit(_MemorySettings()));
  });

  tearDown(() async {
    await getIt.reset();
  });

  for (final locale in const [Locale('ar'), Locale('en')]) {
    for (final fromLeft in const [true, false]) {
      testWidgets(
        'swipe ${fromLeft ? 'left' : 'right'} in ${locale.languageCode} leaves settings once',
        (tester) async {
          final router = await _pump(tester, locale);
          router.push(RouteNames.settings);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          expect(find.byType(SettingsView), findsOneWidget);

          await _swipe(tester, fromLeft: fromLeft);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          expect(find.byType(SettingsView), findsNothing);
          expect(find.byType(RoleView), findsOneWidget);

          await _swipe(tester, fromLeft: fromLeft);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          expect(find.byType(RoleView), findsOneWidget);
          debugDefaultTargetPlatformOverride = null;
        },
      );
    }
  }

  testWidgets('one swipe from privacy returns to settings', (tester) async {
    final router = await _pump(tester, const Locale('en'));
    router.push(RouteNames.settings);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    router.push(RouteNames.privacy);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(PrivacyView), findsOneWidget);

    await _swipe(tester, fromLeft: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(PrivacyView), findsNothing);
    expect(find.byType(SettingsView), findsOneWidget);
    expect(find.byType(RoleView), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('go parent then back shows home', (tester) async {
    final router = await _pump(tester, const Locale('ar'));
    router.go(RouteNames.parent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(FindPhonePage), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('رجوع'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(RoleView), findsOneWidget);
    expect(find.byType(FindPhonePage), findsNothing);

    router.go(RouteNames.parent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(RoleView), findsOneWidget);
    expect(find.byType(FindPhonePage), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('swipe on parent live opens the end question', (tester) async {
    session.push(phase: ParentPhase.live, link: LinkState.live);
    final router = await _pump(
      tester,
      const Locale('en'),
      initial: RouteNames.parentLive,
    );
    expect(find.byType(LivePage), findsOneWidget);

    await _swipe(tester, fromLeft: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(EndSheet), findsOneWidget);
    expect(find.text('End monitoring?'), findsOneWidget);
    expect(find.byType(LivePage), findsOneWidget);
    expect(find.byType(RoleView), findsNothing);
    expect(router.state.uri.path, RouteNames.parentLive);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('back on baby live, dim and QR', (tester) async {
    final router = await _pump(
      tester,
      const Locale('ar'),
      initial: RouteNames.baby,
    );
    await tester.pump();
    expect(find.byType(BabyWaitingView), findsOneWidget);

    await tester.tap(find.text('رمز QR'));
    await tester.pump();
    expect(find.byType(BabyQrView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(BabyWaitingView), findsOneWidget);
    expect(find.byType(BabyQrView), findsNothing);

    baby.push(watching: 1);
    await tester.pump();
    expect(find.byType(BabyLiveView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(EndSheet), findsOneWidget);
    expect(find.text('لن يرى الوالدان الطفل أو يسمعاه'), findsOneWidget);
    expect(find.byType(BabyLiveView), findsOneWidget);

    await tester.tap(find.text('متابعة المراقبة'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(EndSheet), findsNothing);

    clock.elapse(const Duration(seconds: 30));
    await tester.pump();
    await tester.pump();
    expect(find.byType(BabyDimView), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(BabyLiveView), findsOneWidget);
    expect(find.byType(BabyDimView), findsNothing);
    expect(router.state.uri.path, RouteNames.baby);
    debugDefaultTargetPlatformOverride = null;
  });
}

Future<GoRouter> _pump(
  WidgetTester tester,
  Locale locale, {
  String initial = RouteNames.role,
}) async {
  tester.view.physicalSize = const Size(780, 2000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = createRouter(initialLocation: initial);
  await tester.pumpWidget(
    BlocProvider.value(
      value: getIt<SettingsCubit>(),
      child: MaterialApp.router(
        locale: locale,
        theme: AppTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
        builder: (context, child) => EdgeBackSwipe(
          router: router,
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
  return router;
}

Future<void> _swipe(WidgetTester tester, {required bool fromLeft}) async {
  final size = tester.view.physicalSize / tester.view.devicePixelRatio;
  final start = Offset(fromLeft ? 8 : size.width - 8, size.height / 2);
  final delta = Offset(fromLeft ? 120 : -120, 0);
  await tester.timedDragFrom(start, delta, const Duration(milliseconds: 300));
}

class _FakeBaby implements BabySessionRepository {
  final _snapshots = StreamController<BabySessionSnapshot>.broadcast();
  BabySessionSnapshot _snapshot = BabySessionSnapshot.idle;

  void push({required int watching}) {
    _snapshot = BabySessionSnapshot(
      running: true,
      watching: watching,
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
