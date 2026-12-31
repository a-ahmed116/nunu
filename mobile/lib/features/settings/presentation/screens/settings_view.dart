import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/nunu_card.dart';
import '../../../../core/widgets/nunu_icons.dart';
import '../../../../core/widgets/screen_bar.dart';
import '../../../../core/widgets/segmented_control.dart';
import '../../domain/app_settings.dart';
import '../../../session/domain/sensitivity_level.dart';
import '../widgets/settings_rows.dart';

class SettingsView extends StatelessWidget {
  const SettingsView({
    super.key,
    required this.settings,
    required this.onLanguage,
    required this.onTheme,
    required this.onCry,
    required this.onMove,
    required this.onAutoNight,
    required this.onFloatingWindow,
    required this.onBack,
    required this.onPrivacy,
    this.onTitleLongPress,
  });

  final AppSettings settings;
  final ValueChanged<LanguageChoice> onLanguage;
  final ValueChanged<ThemeChoice> onTheme;
  final ValueChanged<SensitivityLevel> onCry;
  final ValueChanged<SensitivityLevel> onMove;
  final ValueChanged<bool> onAutoNight;
  final ValueChanged<bool> onFloatingWindow;
  final VoidCallback onBack;
  final VoidCallback onPrivacy;
  final VoidCallback? onTitleLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final brightness = Theme.of(context).brightness;
    final locale = Localizations.localeOf(context);
    final languageValue = _languageSegmentValue(settings.language, locale);

    return Material(
      color: AppColors.ground(brightness),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: MediaQuery.paddingOf(context).top + 5),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xl,
              ),
              child: ScreenBar(
                backLabel: l10n.back,
                title: l10n.settings,
                onBack: onBack,
                onTitleLongPress: onTitleLongPress,
              ),
            ),
            const SizedBox(height: 14),
            SettingsSectionLabel(label: l10n.general),
            const SizedBox(height: 6),
            SettingsGroupedCard(
              children: [
                SettingsInlineRow<LanguageChoice>(
                  icon: NunuGlyph.globe,
                  label: l10n.language,
                  value: languageValue,
                  semanticLabel: l10n.language,
                  items: [
                    SegmentedItem(
                      value: LanguageChoice.ar,
                      label: l10n.languageArabic,
                    ),
                    SegmentedItem(
                      value: LanguageChoice.en,
                      label: l10n.languageEnglish,
                    ),
                  ],
                  onChanged: onLanguage,
                ),
                const CardDivider(inset: 16),
                SettingsInlineRow<ThemeChoice>(
                  icon: NunuGlyph.theme,
                  label: l10n.theme,
                  value: settings.theme,
                  semanticLabel: l10n.theme,
                  items: [
                    SegmentedItem(
                      value: ThemeChoice.auto,
                      label: l10n.themeAuto,
                    ),
                    SegmentedItem(
                      value: ThemeChoice.dark,
                      label: l10n.themeDark,
                    ),
                    SegmentedItem(
                      value: ThemeChoice.light,
                      label: l10n.themeLight,
                    ),
                  ],
                  onChanged: onTheme,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SettingsSectionLabel(label: l10n.alerts),
            const SizedBox(height: 6),
            SettingsGroupedCard(
              children: [
                SettingsStackedSensitivityRow<SensitivityLevel>(
                  icon: NunuGlyph.soundBars,
                  label: l10n.cryingSensitivity,
                  value: settings.cry,
                  semanticLabel: l10n.cryingSensitivity,
                  items: _sensitivityItems(l10n),
                  onChanged: onCry,
                ),
                const CardDivider(inset: 16),
                SettingsStackedSensitivityRow<SensitivityLevel>(
                  icon: NunuGlyph.pulse,
                  label: l10n.movementSensitivity,
                  value: settings.move,
                  semanticLabel: l10n.movementSensitivity,
                  items: _sensitivityItems(l10n),
                  onChanged: onMove,
                ),
              ],
            ),
            const SizedBox(height: 16),
            SettingsSectionLabel(label: l10n.monitoring),
            const SizedBox(height: 6),
            SettingsGroupedCard(
              children: [
                SettingsSwitchRow(
                  icon: NunuGlyph.moon,
                  title: l10n.automaticNightMode,
                  subtitle: l10n.automaticNightModeBody,
                  value: settings.autoNight,
                  onChanged: onAutoNight,
                  semanticLabel: l10n.automaticNightMode,
                ),
                const CardDivider(inset: 16),
                SettingsSwitchRow(
                  icon: NunuGlyph.pip,
                  title: l10n.floatingWindowOnExit,
                  subtitle: l10n.floatingWindowOnExitBody,
                  value: settings.floatingWindow,
                  onChanged: onFloatingWindow,
                  semanticLabel: l10n.floatingWindowOnExit,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.xl,
              ),
              child: SettingsPrivacyRow(
                label: l10n.privacy,
                onPressed: onPrivacy,
              ),
            ),
            SizedBox(
              height: math.max(MediaQuery.paddingOf(context).bottom, 16),
            ),
          ],
        ),
      ),
    );
  }

  static LanguageChoice _languageSegmentValue(
    LanguageChoice language,
    Locale locale,
  ) {
    return switch (language) {
      LanguageChoice.ar => LanguageChoice.ar,
      LanguageChoice.en => LanguageChoice.en,
      LanguageChoice.system =>
        locale.languageCode == 'ar' ? LanguageChoice.ar : LanguageChoice.en,
    };
  }

  static List<SegmentedItem<SensitivityLevel>> _sensitivityItems(
    AppLocalizations l10n,
  ) {
    return [
      SegmentedItem(value: SensitivityLevel.low, label: l10n.sensitivityLow),
      SegmentedItem(
        value: SensitivityLevel.medium,
        label: l10n.sensitivityMedium,
      ),
      SegmentedItem(value: SensitivityLevel.high, label: l10n.sensitivityHigh),
    ];
  }
}
