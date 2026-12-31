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
import 'package:nunu/core/widgets/edge_rim.dart';
import 'package:nunu/core/widgets/video_surface.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/parent/presentation/bloc/live_bloc.dart';
import 'package:nunu/features/parent/presentation/screens/live_page.dart';
import 'package:nunu/features/parent/presentation/screens/live_view.dart';
import 'package:nunu/features/parent/presentation/bloc/live_event.dart';
import 'package:nunu/core/widgets/end_sheet.dart';
import 'package:nunu/features/parent/presentation/widgets/live_pip_content.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/settings/presentation/screens/settings_view.dart';
import 'package:nunu/features/session/domain/discovery_repository.dart';
import 'package:nunu/features/session/domain/link_state.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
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
    expect(find.text('جارٍ الاتصال'), findsOneWidget);
    expect(find.text('هادئ'), findsNothing);
    expect(find.text('0:00:03'), findsOneWidget);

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

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    session.push(
      phase: ParentPhase.ended,
      link: LinkState.live,
      reason: ParentEndReason.user,
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(RoleView), findsOneWidget);
    expect(find.byType(LivePage), findsNothing);
    await tester.runAsync(() => bloc.close());
    expect(session.ended, greaterThan(0));
    expect(bloc.isClosed, isTrue);
  });

  testWidgets('alarm with settings open shows the stop button', (tester) async {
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

    router.push(RouteNames.settings);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsView), findsOneWidget);

    session.push(
      phase: ParentPhase.live,
      link: LinkState.lost,
      siren: true,
    );
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byType(SettingsView), findsNothing);
    expect(find.text('إيقاف الإنذار'), findsOneWidget);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('pip keeps the same video surface', (tester) async {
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

    final before = tester.state(
      find.byWidgetPredicate(
        (widget) => widget is VideoSurface && widget.key is GlobalKey,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.byType(LivePipContent), findsOneWidget);
    expect(find.byType(LiveView), findsNothing);
    final after = tester.state(
      find.byWidgetPredicate(
        (widget) => widget is VideoSurface && widget.key is GlobalKey,
      ),
    );
    expect(identical(before, after), isTrue);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byType(LiveView), findsOneWidget);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('quiet waits for the first frame and crying does not', (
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
    expect(find.text('جارٍ الاتصال'), findsOneWidget);
    expect(find.text('هادئ'), findsNothing);
    expect(
      tester.widget<EdgeRim>(find.byType(EdgeRim)).state,
      EdgeRimState.reconnecting,
    );

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    bloc.add(const LiveEvent.firstFrame());
    await tester.pump();
    expect(find.text('هادئ'), findsOneWidget);
    expect(find.text('جارٍ الاتصال'), findsNothing);
    expect(
      tester.widget<EdgeRim>(find.byType(EdgeRim)).state,
      EdgeRimState.quiet,
    );

    session.push(
      phase: ParentPhase.live,
      link: LinkState.live,
      remoteStream: 'stream-2',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('جارٍ الاتصال'), findsOneWidget);

    session.push(
      phase: ParentPhase.live,
      link: LinkState.live,
      crying: true,
      remoteStream: 'stream-2',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('بكاء'), findsOneWidget);
    expect(find.text('جارٍ الاتصال'), findsNothing);

    await tester.runAsync(() => bloc.close());
  });

  testWidgets('close during the siren stops the alarm and asks to end', (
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

    session.push(phase: ParentPhase.live, link: LinkState.lost, siren: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('إيقاف الإنذار'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('إغلاق'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(session.alarmStops, 1);
    expect(find.text('إيقاف الإنذار'), findsNothing);
    expect(find.byType(EndSheet), findsOneWidget);
    expect(find.text('إنهاء المراقبة؟'), findsOneWidget);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('siren while the end question is open shows the stop button', (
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

    tester.element(find.byType(LiveView)).read<LiveBloc>().add(
      const LiveEvent.endPressed(),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(EndSheet), findsOneWidget);

    session.push(phase: ParentPhase.live, link: LinkState.lost, siren: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('إيقاف الإنذار'), findsOneWidget);
    expect(find.byType(EndSheet), findsNothing);
    expect(find.text('إنهاء المراقبة؟'), findsNothing);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('after stop alarm the end question opens during a fault', (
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

    session.push(phase: ParentPhase.live, link: LinkState.lost, siren: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    await tester.tap(find.text('إيقاف الإنذار'));
    await tester.pump();
    session.push(phase: ParentPhase.live, link: LinkState.lost, siren: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('إيقاف الإنذار'), findsNothing);

    await tester.tap(find.bySemanticsLabel('إغلاق'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(EndSheet), findsOneWidget);
    expect(find.text('إنهاء المراقبة؟'), findsOneWidget);
    expect(find.text('إيقاف الإنذار'), findsNothing);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('ten snapshots with the same track give one attach', (
    tester,
  ) async {
    await _openLive(tester, stream: _TrackStream('track-a'));
    _firstFrame(tester);
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      session.push(
        phase: ParentPhase.live,
        link: LinkState.live,
        remoteStream: _TrackStream('track-a'),
      );
      await tester.pump();
    }
    expect(session.attachedTracks, ['track-a']);

    session.push(
      phase: ParentPhase.live,
      link: LinkState.live,
      remoteStream: _TrackStream('track-b'),
    );
    await tester.pump();
    _firstFrame(tester);
    await tester.pump();
    expect(session.attachedTracks, ['track-a', 'track-b']);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('attach false then true gives two calls and no third', (
    tester,
  ) async {
    session.attachResults.addAll([false, true]);
    await _openLive(tester, stream: _TrackStream('track-a'));
    _firstFrame(tester);
    await tester.pump();
    expect(session.attachedTracks, ['track-a']);

    session.push(
      phase: ParentPhase.live,
      link: LinkState.live,
      remoteStream: _TrackStream('track-a'),
    );
    await tester.pump();
    expect(session.attachedTracks, ['track-a', 'track-a']);

    session.push(
      phase: ParentPhase.live,
      link: LinkState.live,
      remoteStream: _TrackStream('track-a'),
    );
    await tester.pump();
    expect(session.attachedTracks, ['track-a', 'track-a']);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('an attach that throws does not stop the next one', (
    tester,
  ) async {
    session.attachThrows = true;
    await _openLive(tester, stream: _TrackStream('track-a'));
    _firstFrame(tester);
    await tester.pump();
    expect(session.attachedTracks, ['track-a']);

    session.push(
      phase: ParentPhase.live,
      link: LinkState.live,
      remoteStream: _TrackStream('track-a'),
    );
    await tester.pump();
    expect(session.attachedTracks, ['track-a', 'track-a']);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });

  testWidgets('floating window off gives no attach', (tester) async {
    await getIt<SettingsCubit>().setFloatingWindow(false);
    await _openLive(tester, stream: _TrackStream('track-a'));
    _firstFrame(tester);
    await tester.pump();
    expect(session.attachedTracks, isEmpty);

    final bloc = tester.element(find.byType(LiveView)).read<LiveBloc>();
    await tester.runAsync(() => bloc.close());
  });
}

Future<void> _openLive(WidgetTester tester, {required Object stream}) async {
  tester.view.physicalSize = const Size(780, 2000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  (getIt<ParentSessionRepository>() as FakeParentSession).push(
    phase: ParentPhase.live,
    link: LinkState.live,
    remoteStream: stream,
  );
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
}

void _firstFrame(WidgetTester tester) {
  final surface = tester.widget<VideoSurface>(
    find.byWidgetPredicate(
      (widget) => widget is VideoSurface && widget.key is GlobalKey,
    ),
  );
  surface.onFirstFrame?.call();
}

class _TrackStream extends MediaStream {
  _TrackStream(this.trackId) : super(trackId, 'test');

  final String trackId;

  @override
  bool? get active => true;

  @override
  Future<void> getMediaTracks() async {}

  @override
  Future<void> addTrack(MediaStreamTrack track, {bool addToNative = true}) async {}

  @override
  Future<void> removeTrack(
    MediaStreamTrack track, {
    bool removeFromNative = true,
  }) async {}

  @override
  List<MediaStreamTrack> getTracks() => [_Track(trackId)];

  @override
  List<MediaStreamTrack> getAudioTracks() => [];

  @override
  List<MediaStreamTrack> getVideoTracks() => [_Track(trackId)];

  @override
  MediaStreamTrack? getTrackById(String trackId) => _Track(this.trackId);

  @override
  Future<void> dispose() async {}

  @override
  Future<MediaStream> clone() async => this;
}

class _Track extends MediaStreamTrack {
  _Track(this._id);

  final String _id;

  @override
  String? get id => _id;

  @override
  String? get label => '';

  @override
  String? get kind => 'video';

  @override
  bool get enabled => true;

  @override
  set enabled(bool value) {}

  @override
  bool get muted => false;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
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
