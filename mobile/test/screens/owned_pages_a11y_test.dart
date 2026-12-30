import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/camera_blocked_view.dart';
import 'package:nunu/features/baby/presentation/bloc/baby_state.dart';
import 'package:nunu/features/baby/presentation/screens/baby_dim_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_live_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_qr_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_waiting_view.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_state.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_view.dart';
import 'package:nunu/features/parent/presentation/screens/scan_view.dart';
import 'package:nunu/features/privacy/presentation/screens/privacy_view.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/presentation/screens/settings_view.dart';

class _Page {
  const _Page(
    this.name,
    this.build, {
    this.locale = const Locale('ar'),
    this.light = false,
    this.size = const Size(390, 844),
    this.textScale = 1,
  });

  final String name;
  final Widget Function() build;
  final Locale locale;
  final bool light;
  final Size size;
  final double textScale;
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
late final MemoryImage _feedPreview;

const _babyPayload =
    'nunu://join?v=1&id=nunuBabyPhone01&a=192.168.1.8&p=17432&n=Baby';
const _babyLive = BabyState(
  phase: BabyPhase.live,
  watcherCount: 1,
  timer: Duration(hours: 1, minutes: 24, seconds: 7),
  glow: false,
);
const _babyDim = BabyState(
  phase: BabyPhase.dim,
  watcherCount: 1,
  timer: Duration(hours: 1, minutes: 24, seconds: 7),
  glow: false,
);

Widget _scanImage() => Image(image: _scanPreview, fit: BoxFit.cover);

Widget _feedImage() => Image(image: _feedPreview, fit: BoxFit.cover);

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

Widget _settings({required Locale locale, required bool light}) {
  return SettingsView(
    settings: AppSettings(
      language: locale.languageCode == 'en'
          ? LanguageChoice.en
          : LanguageChoice.ar,
      theme: light ? ThemeChoice.light : ThemeChoice.dark,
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
  _Page('Role', _role),
  _Page('RoleLight', _role, light: true),
  _Page('RoleEnglish', _role, locale: const Locale('en')),
  ..._variants('Role', _role).skip(1),
  _Page('Settings', () => _settings(locale: const Locale('ar'), light: false)),
  _Page(
    'SettingsLight',
    () => _settings(locale: const Locale('ar'), light: true),
    light: true,
  ),
  _Page(
    'SettingsEnglish',
    () => _settings(locale: const Locale('en'), light: false),
    locale: const Locale('en'),
  ),
  _Page(
    'Settings-en',
    () => _settings(locale: const Locale('en'), light: false),
    locale: const Locale('en'),
  ),
  _Page(
    'Settings-small',
    () => _settings(locale: const Locale('ar'), light: false),
    size: const Size(360, 640),
  ),
  _Page(
    'Settings-200',
    () => _settings(locale: const Locale('ar'), light: false),
    textScale: 2,
  ),
  ..._variants('Privacy', () => PrivacyView(onBack: () {})),
  _Page('PrivacyLight', () => PrivacyView(onBack: () {}), light: true),
  _Page(
    'PrivacyEnglish',
    () => PrivacyView(onBack: () {}),
    locale: const Locale('en'),
  ),
  ..._variants(
    'Nearby',
    () => _find(const FindPhoneState.nearby(phones: [_iphone])),
  ),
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
  _Page(
    'NearbyBusy',
    () => _find(const FindPhoneState.nearby(phones: [_busyPhone])),
  ),
  _Page(
    'NearbyConnecting',
    () => _find(const FindPhoneState.connecting(phone: _iphone)),
  ),
  _Page('NetworkBlocked', () => _find(const FindPhoneState.networkBlocked())),
  _Page(
    'ScanInvalid',
    () => ScanView(onBack: () {}, preview: _scanImage(), invalid: true),
  ),
  ..._variants(
    'BabyWaiting',
    () => BabyWaitingView(onBack: () {}, onQr: () {}),
  ),
  ..._variants(
    'BabyQr',
    () => BabyQrView(qr: _babyPayload, onBack: () {}, onHide: () {}),
  ),
  ..._variants(
    'BabyLive',
    () => BabyLiveView(
      state: _babyLive,
      preview: _feedImage(),
      onEnd: () {},
      onTap: () {},
    ),
  ),
  _Page(
    'BabyLiveGlow',
    () => BabyLiveView(
      state: _babyLive.copyWith(glow: true),
      onEnd: () {},
      onTap: () {},
    ),
  ),
  ..._variants(
    'BabyDim',
    () => BabyDimView(state: _babyDim, onShowCamera: () {}),
  ),
  _Page(
    'BabyDimGlow',
    () =>
        BabyDimView(state: _babyDim.copyWith(glow: true), onShowCamera: () {}),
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
    _feedPreview = MemoryImage(
      File('../docs/mobile/design/assets/feed.png').readAsBytesSync(),
    );
  });

  testWidgets('owned pages meet tap and label guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      for (final page in _pages) {
        tester.view.physicalSize = Size(
          page.size.width * 2,
          page.size.height * 2,
        );
        tester.view.devicePixelRatio = 2;
        tester.view.padding = const FakeViewPadding(top: 94, bottom: 68);

        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(
              size: page.size,
              devicePixelRatio: 2,
              textScaler: TextScaler.linear(page.textScale),
              padding: const EdgeInsets.only(top: 47, bottom: 34),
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
              home: page.build(),
            ),
          ),
        );
        await tester.pump();
        await tester.runAsync(() async {
          final context = tester.element(find.byType(MaterialApp));
          for (final asset in const [
            'assets/images/role-parent.png',
            'assets/images/role-baby.png',
            'assets/images/role-parent-light.png',
            'assets/images/role-baby-light.png',
          ]) {
            await precacheImage(AssetImage(asset), context);
          }
          if (page.name.startsWith('Scan')) {
            await precacheImage(_scanPreview, context);
          }
          if (page.name.startsWith('BabyLive')) {
            await precacheImage(_feedPreview, context);
          }
        });
        await tester.pump();

        await expectLater(
          tester,
          meetsGuideline(androidTapTargetGuideline),
          reason: page.name,
        );
        await expectLater(
          tester,
          meetsGuideline(labeledTapTargetGuideline),
          reason: page.name,
        );
      }
    } finally {
      handle.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetPadding();
    }
  });
}
