import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';
import 'package:nunu/core/theme/app_theme.dart';
import 'package:nunu/features/baby/presentation/screens/baby_no_mic_view.dart';

void main() {
  const titles = {
    ('en', false): ("The microphone isn't working", 'Skip'),
    ('en', true): ('The microphone is off', 'Skip'),
    ('ar', false): ('الميكروفون لا يعمل', 'تخطّي'),
    ('ar', true): ('الميكروفون مغلق', 'تخطّي'),
  };
  for (final entry in titles.entries) {
    final (language, refused) = entry.key;
    final (title, skip) = entry.value;
    testWidgets('no mic screen $language refused=$refused', (tester) async {
      tester.view.physicalSize = const Size(780, 1688);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      var skips = 0;
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(language),
          theme: AppTheme.dark(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: BabyNoMicView(
            refused: refused,
            onBack: () {},
            onOpenSettings: () {},
            onRetry: () {},
            onSkip: () => skips++,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.textContaining(title, findRichText: true), findsWidgets);
      await tester.tap(find.text(skip));
      expect(skips, 1);
    });
  }
}
