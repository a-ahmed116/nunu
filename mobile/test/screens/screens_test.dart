import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_colors.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/always_dark.dart';
import 'package:nunu/core/widgets/edge_rim.dart';
import 'package:nunu/features/privacy/presentation/screens/privacy_view.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/presentation/screens/settings_view.dart';

const _rimPages = <String, EdgeRimState>{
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
};

class _ScreenPage {
  const _ScreenPage({
    required this.name,
    required this.kind,
    required this.locale,
    required this.light,
    this.size = const Size(390, 844),
    this.textScale = 1,
    this.topInset = 47,
  });

  final String name;
  final String kind;
  final Locale locale;
  final bool light;
  final Size size;
  final double textScale;
  final double topInset;
}

const _screenPages = <_ScreenPage>[
  _ScreenPage(name: 'Role', kind: 'role', locale: Locale('ar'), light: false),
  _ScreenPage(name: 'RoleLight', kind: 'role', locale: Locale('ar'), light: true),
  _ScreenPage(name: 'RoleEnglish', kind: 'role', locale: Locale('en'), light: false),
  _ScreenPage(name: 'Role-en', kind: 'role', locale: Locale('en'), light: false),
  _ScreenPage(
    name: 'Role-small',
    kind: 'role',
    locale: Locale('ar'),
    light: false,
    size: Size(360, 640),
  ),
  _ScreenPage(
    name: 'Role-200',
    kind: 'role',
    locale: Locale('ar'),
    light: false,
    textScale: 2,
  ),
  _ScreenPage(
    name: 'Role-inset24',
    kind: 'role',
    locale: Locale('ar'),
    light: false,
    topInset: 24,
  ),
  _ScreenPage(name: 'Settings', kind: 'settings', locale: Locale('ar'), light: false),
  _ScreenPage(
    name: 'SettingsLight',
    kind: 'settings',
    locale: Locale('ar'),
    light: true,
  ),
  _ScreenPage(
    name: 'SettingsEnglish',
    kind: 'settings',
    locale: Locale('en'),
    light: false,
  ),
  _ScreenPage(name: 'Settings-en', kind: 'settings', locale: Locale('en'), light: false),
  _ScreenPage(
    name: 'Settings-small',
    kind: 'settings',
    locale: Locale('ar'),
    light: false,
    size: Size(360, 640),
  ),
  _ScreenPage(
    name: 'Settings-200',
    kind: 'settings',
    locale: Locale('ar'),
    light: false,
    textScale: 2,
  ),
  _ScreenPage(
    name: 'Settings-inset59',
    kind: 'settings',
    locale: Locale('ar'),
    light: false,
    topInset: 59,
  ),
  _ScreenPage(name: 'Privacy', kind: 'privacy', locale: Locale('ar'), light: false),
  _ScreenPage(
    name: 'PrivacyLight',
    kind: 'privacy',
    locale: Locale('ar'),
    light: true,
  ),
  _ScreenPage(
    name: 'PrivacyEnglish',
    kind: 'privacy',
    locale: Locale('en'),
    light: false,
  ),
  _ScreenPage(name: 'Privacy-en', kind: 'privacy', locale: Locale('en'), light: false),
  _ScreenPage(
    name: 'Privacy-small',
    kind: 'privacy',
    locale: Locale('ar'),
    light: false,
    size: Size(360, 640),
  ),
  _ScreenPage(
    name: 'Privacy-200',
    kind: 'privacy',
    locale: Locale('ar'),
    light: false,
    textScale: 2,
  ),
];

AppSettings _settingsFor(_ScreenPage page) {
  return AppSettings(
    language: page.locale.languageCode == 'en'
        ? LanguageChoice.en
        : LanguageChoice.ar,
    theme: page.light ? ThemeChoice.light : ThemeChoice.dark,
    cry: SensitivityLevel.medium,
    move: SensitivityLevel.low,
    autoNight: true,
    floatingWindow: true,
  );
}

Widget _screenFor(_ScreenPage page) {
  switch (page.kind) {
    case 'role':
      return RoleView(
        onParent: () {},
        onBaby: () {},
        onLanguage: () {},
        onSettings: () {},
      );
    case 'settings':
      return SettingsView(
        settings: _settingsFor(page),
        onLanguage: (_) {},
        onTheme: (_) {},
        onCry: (_) {},
        onMove: (_) {},
        onAutoNight: (_) {},
        onFloatingWindow: (_) {},
        onBack: () {},
        onPrivacy: () {},
      );
    default:
      return PrivacyView(onBack: () {});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final font = FontLoader('ReadexPro')
      ..addFont(rootBundle.load('assets/fonts/ReadexPro-Variable.ttf'));
    await font.load();
    Directory('build/screens').createSync(recursive: true);
  });

  for (final entry in _rimPages.entries) {
    testWidgets('render ${entry.key}', (tester) async {
      tester.view.physicalSize = const Size(1170, 2532);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 141, bottom: 102);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      final withFeed = entry.key == 'Live' ||
          entry.key == 'LiveCrying' ||
          entry.key == 'BabyLive';
      final key = GlobalKey();
      MemoryImage? feed;
      if (withFeed) {
        final bytes = File('../docs/mobile/design/assets/feed.png').readAsBytesSync();
        feed = MemoryImage(bytes);
      }
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(390, 844),
            devicePixelRatio: 3,
            textScaler: TextScaler.linear(1),
            padding: EdgeInsets.only(top: 47, bottom: 34),
            disableAnimations: true,
          ),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.dark(),
            home: AlwaysDark(
              child: RepaintBoundary(
                key: key,
                child: ColoredBox(
                  color: withFeed ? AppColors.black : AppColors.groundDark,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (feed != null) Image(image: feed, fit: BoxFit.cover),
                      EdgeRim(state: entry.value),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      if (feed != null) {
        await tester.runAsync(() async {
          await precacheImage(feed!, tester.element(find.byType(EdgeRim)));
        });
      }
      await tester.pump();

      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screens/${entry.key}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }

  for (final page in _screenPages) {
    testWidgets('render ${page.name}', (tester) async {
      const dpr = 2.0;
      tester.view.physicalSize = Size(page.size.width * dpr, page.size.height * dpr);
      tester.view.devicePixelRatio = dpr;
      tester.view.padding = FakeViewPadding(top: page.topInset * dpr, bottom: 68);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);

      final key = GlobalKey();
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: page.size,
            devicePixelRatio: dpr,
            textScaler: TextScaler.linear(page.textScale),
            padding: EdgeInsets.only(top: page.topInset, bottom: 34),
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
            home: RepaintBoundary(
              key: key,
              child: _screenFor(page),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        final context = key.currentContext!;
        for (final asset in const [
          'assets/images/role-parent.png',
          'assets/images/role-baby.png',
          'assets/images/role-parent-light.png',
          'assets/images/role-baby-light.png',
        ]) {
          await precacheImage(AssetImage(asset), context);
        }
      });
      await tester.pump();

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
}
