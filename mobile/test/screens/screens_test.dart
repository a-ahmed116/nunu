import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/di/injection.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/router/app_router.dart';
import 'package:nunu/core/router/route_names.dart';
import 'package:nunu/core/theme/app_colors.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/always_dark.dart';
import 'package:nunu/core/widgets/camera_blocked_view.dart';
import 'package:nunu/core/widgets/edge_rim.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_state.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_view.dart';
import 'package:nunu/features/parent/presentation/screens/scan_view.dart';
import 'package:nunu/features/privacy/presentation/screens/privacy_view.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/session/domain/discovery_repository.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:nunu/features/settings/presentation/screens/settings_view.dart';
import 'package:nunu_native/nunu_native.dart';

import '../parent_session_fake.dart';
import '../session_fakes.dart';

class _Page {
  const _Page(
    this.name,
    this.build, {
    this.locale = const Locale('ar'),
    this.light = false,
    this.size = const Size(390, 844),
    this.textScale = 1,
    this.topInset = 47,
    this.rim,
    this.feed = false,
  });

  final String name;
  final Widget Function() build;
  final Locale locale;
  final bool light;
  final Size size;
  final double textScale;
  final double topInset;
  final EdgeRimState? rim;
  final bool feed;
}

const _iphone = NearbyPhone(
  id: '1',
  name: 'iPhone 13',
  busy: false,
  addresses: ['192.168.1.8'],
  port: 17432,
);
const _galaxy = NearbyPhone(
  id: '2',
  name: 'Galaxy A54',
  busy: true,
  addresses: ['192.168.1.9'],
  port: 17432,
);
const _busyPhone = NearbyPhone(
  id: '1',
  name: 'iPhone 13',
  busy: true,
  addresses: ['192.168.1.8'],
  port: 17432,
);

late final MemoryImage _scanPreview;

Widget _scanImage() => Image(image: _scanPreview, fit: BoxFit.cover);

Widget _find(FindPhoneState state) {
  return FindPhoneView(
    state: state,
    onBack: () {},
    onConnect: (_) {},
    onQr: () {},
    onRetry: () {},
    onOpenSettings: () {},
  );
}

Widget _role() {
  return RoleView(
    onParent: () {},
    onBaby: () {},
    onLanguage: () {},
    onSettings: () {},
  );
}

Widget _settings(_Page page) {
  return SettingsView(
    settings: AppSettings(
      language: page.locale.languageCode == 'en'
          ? LanguageChoice.en
          : LanguageChoice.ar,
      theme: page.light ? ThemeChoice.light : ThemeChoice.dark,
      cry: SensitivityLevel.medium,
      move: SensitivityLevel.low,
      autoNight: true,
      floatingWindow: true,
    ),
    onLanguage: (_) {},
    onTheme: (_) {},
    onCry: (_) {},
    onMove: (_) {},
    onAutoNight: (_) {},
    onFloatingWindow: (_) {},
    onBack: () {},
    onPrivacy: () {},
  );
}

List<_Page> _variants(String name, Widget Function() build) {
  return [
    _Page(name, build),
    _Page('$name-en', build, locale: const Locale('en')),
    _Page('$name-small', build, size: const Size(360, 640)),
    _Page('$name-200', build, textScale: 2),
  ];
}

final _pages = <_Page>[
  for (final entry in const {
    'RimQuiet': EdgeRimState.quiet,
    'RimCrying': EdgeRimState.crying,
    'RimReconnecting': EdgeRimState.reconnecting,
    'RimLost': EdgeRimState.lost,
    'RimWaiting': EdgeRimState.waiting,
    'RimFound': EdgeRimState.found,
    'RimAttention': EdgeRimState.attention,
    'RimSearching': EdgeRimState.searching,
    'RimBabyLive': EdgeRimState.babyLive,
    'RimDim': EdgeRimState.dim,
    'Live': EdgeRimState.quiet,
    'LiveCrying': EdgeRimState.crying,
    'BabyLive': EdgeRimState.babyLive,
  }.entries)
    _Page(
      entry.key,
      () => const SizedBox.shrink(),
      rim: entry.value,
      feed: entry.key == 'Live' ||
          entry.key == 'LiveCrying' ||
          entry.key == 'BabyLive',
    ),
  _Page('Role', _role),
  _Page('RoleLight', _role, light: true),
  _Page('RoleEnglish', _role, locale: const Locale('en')),
  ..._variants('Role', _role).skip(1),
  _Page('Role-inset24', _role, topInset: 24),
  _Page('Settings', () => const SizedBox.shrink()),
  _Page('SettingsLight', () => const SizedBox.shrink(), light: true),
  _Page(
    'SettingsEnglish',
    () => const SizedBox.shrink(),
    locale: const Locale('en'),
  ),
  ..._variants('Settings', () => const SizedBox.shrink()).skip(1),
  _Page('Settings-inset59', () => const SizedBox.shrink(), topInset: 59),
  _Page('Privacy', () => PrivacyView(onBack: () {})),
  _Page('PrivacyLight', () => PrivacyView(onBack: () {}), light: true),
  _Page(
    'PrivacyEnglish',
    () => PrivacyView(onBack: () {}),
    locale: const Locale('en'),
  ),
  ..._variants('Privacy', () => PrivacyView(onBack: () {})).skip(1),
  ..._variants('Nearby', () => _find(const FindPhoneState.nearby(phones: [_iphone]))),
  ..._variants(
    'NearbyMany',
    () => _find(const FindPhoneState.nearby(phones: [_iphone, _galaxy])),
  ),
  ..._variants('Searching', () => _find(const FindPhoneState.searching())),
  ..._variants(
    'Unreachable',
    () => _find(const FindPhoneState.unreachable(phone: _iphone)),
  ),
  ..._variants('Scan', () => ScanView(onBack: () {}, preview: _scanImage())),
  ..._variants(
    'CameraBlocked',
    () => CameraBlockedView(
      kind: CameraBlockedKind.camera,
      onBack: () {},
      onOpenSettings: () {},
      onRetry: () {},
    ),
  ),
  _Page('NearbyBusy', () => _find(const FindPhoneState.nearby(phones: [_busyPhone]))),
  _Page(
    'NearbyConnecting',
    () => _find(const FindPhoneState.connecting(phone: _iphone)),
  ),
  _Page('NetworkBlocked', () => _find(const FindPhoneState.networkBlocked())),
  _Page(
    'ScanInvalid',
    () => ScanView(onBack: () {}, preview: _scanImage(), invalid: true),
  ),
  _Page(
    'CameraBlockedScan',
    () => CameraBlockedView(
      kind: CameraBlockedKind.scan,
      onBack: () {},
      onOpenSettings: () {},
      onRetry: () {},
    ),
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('ReadexPro')
      ..addFont(rootBundle.load('assets/fonts/ReadexPro-Variable.ttf'));
    await font.load();
    _scanPreview = MemoryImage(
      File('../docs/mobile/design/assets/scan.png').readAsBytesSync(),
    );
    Directory('build/screens').createSync(recursive: true);
  });

  for (final page in _pages) {
    testWidgets('render ${page.name}', (tester) async {
      final rim = page.rim != null;
      final dpr = rim ? 3.0 : 2.0;
      final size = rim ? const Size(390, 844) : page.size;
      tester.view.physicalSize = Size(size.width * dpr, size.height * dpr);
      tester.view.devicePixelRatio = dpr;
      tester.view.padding = FakeViewPadding(
        top: (rim ? 47 : page.topInset) * dpr,
        bottom: (rim ? 34 : 34) * dpr,
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      final key = GlobalKey();
      MemoryImage? feed;
      if (page.feed) {
        feed = MemoryImage(
          File('../docs/mobile/design/assets/feed.png').readAsBytesSync(),
        );
      }
      final home = rim
          ? AlwaysDark(
              child: ColoredBox(
                color: page.feed ? AppColors.black : AppColors.groundDark,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (feed != null) Image(image: feed, fit: BoxFit.cover),
                    EdgeRim(state: page.rim!),
                  ],
                ),
              ),
            )
          : page.name.startsWith('Settings')
          ? _settings(page)
          : page.build();

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: size,
            devicePixelRatio: dpr,
            textScaler: TextScaler.linear(page.textScale),
            padding: EdgeInsets.only(
              top: rim ? 47 : page.topInset,
              bottom: 34,
            ),
            disableAnimations: true,
          ),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: page.locale,
            theme: page.light ? AppTheme.light() : AppTheme.dark(),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(key: key, child: home),
          ),
        ),
      );
      await tester.runAsync(() async {
        final context = key.currentContext!;
        if (feed != null) {
          await precacheImage(feed, context);
        }
        if (!rim) {
          for (final asset in const [
            'assets/images/role-parent.png',
            'assets/images/role-baby.png',
            'assets/images/role-parent-light.png',
            'assets/images/role-baby-light.png',
          ]) {
            await precacheImage(AssetImage(asset), context);
          }
        }
        if (page.name.startsWith('Scan')) {
          await precacheImage(_scanPreview, context);
        }
      });
      await tester.pump();
      if (!rim) await tester.pump();

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: dpr);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screens/${page.name}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }

  testWidgets('system back from parent returns to Role', (tester) async {
    tester.view.physicalSize = const Size(780, 1688);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    await getIt.reset();
    getIt.registerSingleton<ParentSessionRepository>(FakeParentSession());
    getIt.registerSingleton<DiscoveryRepository>(FakeDiscovery());
    getIt.registerSingleton<NunuNative>(FakeNative());
    addTearDown(getIt.reset);

    final router = createRouter(initialLocation: RouteNames.role);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(390, 844),
          devicePixelRatio: 2,
          padding: EdgeInsets.only(top: 47, bottom: 34),
        ),
        child: BlocProvider(
          create: (_) => SettingsCubit(_MemorySettings()),
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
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
      ),
    );
    await tester.pump();
    await tester.runAsync(() async {
      final context = tester.element(find.byType(RoleView));
      for (final asset in const [
        'assets/images/role-parent.png',
        'assets/images/role-baby.png',
      ]) {
        await precacheImage(AssetImage(asset), context);
      }
    });
    await tester.pump();
    await tester.tap(find.text('هاتف الوالدين'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('نبحث عن هاتف الطفل'), findsOneWidget);

    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('كيف ستستخدم هذا الهاتف؟'), findsOneWidget);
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
