import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/camera_blocked_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_no_mic_view.dart';
import 'package:nunu/features/baby/presentation/screens/baby_qr_view.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_state.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_view.dart';
import 'package:nunu/features/parent/presentation/screens/scan_view.dart';
import 'package:nunu/features/privacy/presentation/screens/privacy_view.dart';
import 'package:nunu/features/role/presentation/screens/role_view.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/presentation/screens/settings_view.dart';

class _Shot {
  const _Shot(
    this.name,
    this.build, {
    this.locale = const Locale('ar'),
    this.light = true,
    this.feed = false,
  });

  final String name;
  final Widget Function() build;
  final Locale locale;
  final bool light;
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

const _qr =
    'nunu://join?v=1&id=baby&a=192.168.1.8&p=17432&n=Baby';

AppSettings _settings({
  required LanguageChoice language,
  required ThemeChoice theme,
}) {
  return AppSettings(
    language: language,
    theme: theme,
    cry: SensitivityLevel.medium,
    move: SensitivityLevel.low,
    autoNight: true,
    floatingWindow: true,
  );
}

Widget _role() => RoleView(
  onParent: () {},
  onBaby: () {},
  onLanguage: () {},
  onSettings: () {},
);

Widget _find(FindPhoneState state) => FindPhoneView(
  state: state,
  onBack: () {},
  onConnect: (_) {},
  onQr: () {},
  onRetry: () {},
  onOpenSettings: () {},
);

Widget _settingsView(AppSettings settings) => SettingsView(
  settings: settings,
  onLanguage: (_) {},
  onTheme: (_) {},
  onCry: (_) {},
  onMove: (_) {},
  onAutoNight: (_) {},
  onFloatingWindow: (_) {},
  onBack: () {},
  onPrivacy: () {},
);

final _shots = <_Shot>[
  _Shot('Main', _role),
  _Shot('RoleEnglish', _role, locale: const Locale('en')),
  _Shot('RoleNight', _role, light: false),
  _Shot(
    'Settings',
    () => _settingsView(
      _settings(language: LanguageChoice.ar, theme: ThemeChoice.light),
    ),
  ),
  _Shot(
    'SettingsNight',
    () => _settingsView(
      _settings(language: LanguageChoice.ar, theme: ThemeChoice.dark),
    ),
    light: false,
  ),
  _Shot(
    'SettingsEnglish',
    () => _settingsView(
      _settings(language: LanguageChoice.en, theme: ThemeChoice.light),
    ),
    locale: const Locale('en'),
  ),
  _Shot('Privacy', () => PrivacyView(onBack: () {})),
  _Shot('Searching', () => _find(const FindPhoneState.searching())),
  _Shot(
    'Nearby',
    () => _find(const FindPhoneState.nearby(phones: [_iphone])),
  ),
  _Shot(
    'NearbyMany',
    () => _find(const FindPhoneState.nearby(phones: [_iphone, _galaxy])),
  ),
  _Shot(
    'Unreachable',
    () => _find(const FindPhoneState.unreachable(phone: _iphone)),
  ),
  _Shot(
    'NetworkBlocked',
    () => _find(const FindPhoneState.networkBlocked()),
  ),
  _Shot(
    'Scan',
    () => ScanView(onBack: () {}, preview: _feed()),
    light: false,
    feed: true,
  ),
  _Shot(
    'CameraBlocked',
    () => CameraBlockedView(
      kind: CameraBlockedKind.scan,
      onBack: () {},
      onOpenSettings: () {},
      onRetry: () {},
    ),
  ),
  _Shot(
    'BabyQr',
    () => BabyQrView(qr: _qr, onBack: () {}, onHide: () {}),
  ),
  _Shot(
    'BabyNoMic',
    () => BabyNoMicView(
      refused: false,
      onBack: () {},
      onOpenSettings: () {},
      onRetry: () {},
      onSkip: () {},
    ),
  ),
];

MemoryImage? _feedImage;

Widget _feed() => Image(image: _feedImage!, fit: BoxFit.cover);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final body = FontLoader('ReadexPro')
      ..addFont(rootBundle.load('assets/fonts/ReadexPro-Variable.ttf'));
    final title = FontLoader('BalooBhaijaan2')
      ..addFont(rootBundle.load('assets/fonts/BalooBhaijaan2-Variable.ttf'));
    await body.load();
    await title.load();
    final bytes = File(
      '../docs/mobile/design/house-and-moon/html/feed.jpg',
    ).readAsBytesSync();
    _feedImage = MemoryImage(Uint8List.fromList(bytes));
    Directory('build/house').createSync(recursive: true);
  });

  for (final shot in _shots) {
    testWidgets(shot.name, (tester) async {
      await _pump(tester, shot, const Size(390, 844), 47, 34);
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/house/${shot.name}.png')
            .writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    });
  }

  for (final shot in _shots) {
    testWidgets('${shot.name} fits 320x568', (tester) async {
      await _pump(tester, shot, const Size(320, 568), 24, 0);
      expect(tester.takeException(), isNull);
    });
  }
}

Future<void> _pump(
  WidgetTester tester,
  _Shot shot,
  Size size,
  double top,
  double bottom,
) async {
  const dpr = 2.0;
  tester.view.physicalSize = Size(size.width * dpr, size.height * dpr);
  tester.view.devicePixelRatio = dpr;
  tester.view.padding = FakeViewPadding(top: top * dpr, bottom: bottom * dpr);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        devicePixelRatio: dpr,
        padding: EdgeInsets.only(top: top, bottom: bottom),
        disableAnimations: true,
      ),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: shot.locale,
        theme: shot.light ? AppTheme.light() : AppTheme.dark(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RepaintBoundary(
          key: const ValueKey('shot'),
          child: shot.build(),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(const ValueKey('shot')));
    await precacheImage(
      const AssetImage('assets/images/logo_day.png'),
      context,
    );
    await precacheImage(
      const AssetImage('assets/images/logo_night.png'),
      context,
    );
  });
  await tester.pump();
  if (shot.feed) {
    await tester.runAsync(() async {
      final context = tester.element(find.byKey(const ValueKey('shot')));
      await precacheImage(_feedImage!, context);
    });
    await tester.pump();
  }
  await tester.pump();
}
