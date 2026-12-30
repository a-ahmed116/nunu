import 'dart:async';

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
import 'package:nunu/features/baby/domain/baby_session_repository.dart';
import 'package:nunu/features/baby/presentation/screens/baby_dim_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_live_view.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../fake_clock.dart';
import '../../../session_fakes.dart';

void main() {
  late _FakeBaby session;
  late FakeClock clock;

  setUp(() async {
    await getIt.reset();
    session = _FakeBaby();
    clock = FakeClock();
    getIt.registerSingleton<BabySessionRepository>(session);
    getIt.registerSingleton<Clock>(clock);
    getIt.registerSingleton<NunuNative>(FakeNative());
  });

  tearDown(() async {
    await getIt.reset();
  });

  testWidgets('parent joins live dim tap live', (tester) async {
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
          routerConfig: createRouter(initialLocation: RouteNames.baby),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('جاهز'), findsOneWidget);

    session.push(watching: 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.byType(BabyLiveView), findsOneWidget);

    clock.elapse(const Duration(seconds: 30));
    await tester.pump();
    expect(find.byType(BabyDimView), findsOneWidget);

    await tester.tap(find.byType(BabyDimView));
    await tester.pump();
    expect(find.byType(BabyLiveView), findsOneWidget);
  });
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
