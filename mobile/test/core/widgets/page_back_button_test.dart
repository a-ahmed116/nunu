import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/round_icon_button.dart';
import 'package:nunu/features/baby/presentation/screens/baby_qr_view.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_state.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_view.dart';
import 'package:nunu/features/parent/presentation/screens/scan_view.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';

const _phones = [
  NearbyPhone(
    id: '1',
    name: 'One',
    busy: false,
    addresses: ['10.0.0.2'],
    port: 17432,
  ),
  NearbyPhone(
    id: '2',
    name: 'Two',
    busy: true,
    addresses: ['10.0.0.3'],
    port: 17432,
  ),
];

void main() {
  for (final locale in const [Locale('ar'), Locale('en')]) {
    for (final top in const [0.0, 24.0, 47.0, 59.0]) {
      for (final size in const [Size(390, 844), Size(360, 640)]) {
        testWidgets(
          'back stays inside the border ${locale.languageCode} $top ${size.width}',
          (tester) async {
            final cases = <(Widget, String)>[
              (
                FindPhoneView(
                  state: const FindPhoneState.searching(),
                  onBack: () {},
                  onConnect: (_) {},
                  onQr: () {},
                  onRetry: () {},
                  onOpenSettings: () {},
                ),
                locale.languageCode == 'ar'
                    ? 'نبحث عن هاتف الطفل'
                    : 'Looking for the baby phone',
              ),
              (
                FindPhoneView(
                  state: const FindPhoneState.nearby(phones: _phones),
                  onBack: () {},
                  onConnect: (_) {},
                  onQr: () {},
                  onRetry: () {},
                  onOpenSettings: () {},
                ),
                locale.languageCode == 'ar' ? 'هواتف قريبة' : 'Phones nearby',
              ),
              (
                ScanView(onBack: () {}),
                locale.languageCode == 'ar'
                    ? 'وجّه الكاميرا نحو الرمز على هاتف الطفل'
                    : 'Point the camera at the code on the baby phone',
              ),
              (
                BabyQrView(
                  qr: 'nunu://join?v=1&id=nunuBabyPhone01&a=10.0.0.2&p=17432&n=Baby',
                  onBack: () {},
                  onHide: () {},
                ),
                locale.languageCode == 'ar'
                    ? 'امسح الرمز بهاتف الوالدين'
                    : 'Scan the code with the parent phone',
              ),
            ];
            for (final item in cases) {
              await _pump(tester, item.$1, locale, top, size);
              final button = tester.getRect(find.byType(RoundIconButton));
              final text = tester.getRect(find.text(item.$2));
              expect(button.top, greaterThanOrEqualTo(6));
              expect(button.bottom, lessThanOrEqualTo(size.height - 6));
              if (locale.languageCode == 'ar') {
                expect(size.width - button.right, 26);
                expect(button.left, greaterThanOrEqualTo(6));
              } else {
                expect(button.left, 26);
                expect(button.right, lessThanOrEqualTo(size.width - 6));
              }
              expect(button.overlaps(text), isFalse);
              expect(text.top, greaterThanOrEqualTo(button.bottom));
            }
          },
        );
      }
    }
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget home,
  Locale locale,
  double top,
  Size size,
) async {
  tester.view.physicalSize = Size(size.width * 2, size.height * 2);
  tester.view.devicePixelRatio = 2;
  tester.view.padding = FakeViewPadding(top: top * 2, bottom: 68);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      theme: AppTheme.dark(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
  await tester.pump();
}
