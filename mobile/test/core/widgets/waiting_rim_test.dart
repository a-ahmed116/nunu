import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/core/widgets/edge_rim.dart';
import 'package:nunu/core/widgets/edge_rim_painter.dart';
import 'package:nunu/features/baby/presentation/screens/baby_waiting_view.dart';
import 'package:nunu/features/parent/presentation/bloc/find_phone_state.dart';
import 'package:nunu/features/parent/presentation/screens/find_phone_view.dart';

void main() {
  for (final top in const [0.0, 24.0, 47.0]) {
    testWidgets('waiting rims match at top $top', (tester) async {
      final parent = await _rim(
        tester,
        top,
        FindPhoneView(
          state: const FindPhoneState.searching(),
          onBack: () {},
          onConnect: (_) {},
          onQr: () {},
          onRetry: () {},
          onOpenSettings: () {},
        ),
      );
      final baby = await _rim(
        tester,
        top,
        BabyWaitingView(onBack: () {}, onQr: () {}),
      );
      expect(parent.state, EdgeRimState.waiting);
      expect(baby.state, EdgeRimState.waiting);
      expect(parent.radius, baby.radius);
      expect(parent.state, baby.state);
    });
  }
}

Future<({EdgeRimState state, double radius})> _rim(
  WidgetTester tester,
  double top,
  Widget home,
) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  tester.view.padding = FakeViewPadding(top: top * 2, bottom: 68);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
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
      home: home,
    ),
  );
  await tester.pump();
  final rim = tester.widget<EdgeRim>(find.byType(EdgeRim));
  final paint = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(EdgeRim),
      matching: find.byType(CustomPaint),
    ),
  );
  final painter = paint.painter! as EdgeRimPainter;
  return (state: rim.state, radius: painter.radius);
}
