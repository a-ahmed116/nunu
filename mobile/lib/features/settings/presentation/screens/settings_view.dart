import 'package:flutter/material.dart';
import 'package:nunu/core/l10n/generated/app_localizations.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/house/design.dart';
import '../../../../core/widgets/house/hills_background.dart';
import '../../../../core/widgets/house/moon_face.dart';
import '../../../../core/widgets/house/stars.dart';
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
    final palette = AppColors.of(context);
    final locale = Localizations.localeOf(context);
    final languageValue = _languageSegmentValue(settings.language, locale);
    const gap = SizedBox(height: 8);

    return Material(
      color: palette.sky,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = constraints.maxWidth / designWidth;
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(child: Stars(scale: scale)),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height:
                    (designHeight - 790 + hillsHeadroom) * scale +
                    bottomExtra(context),
                child: HillsBackground(scale: scale),
              ),
              SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  designTop(context, 56),
                  24,
                  34 + bottomExtra(context),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: ScreenBar(
                            backLabel: l10n.back,
                            title: l10n.settings,
                            onBack: onBack,
                            onTitleLongPress: onTitleLongPress,
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsetsDirectional.only(top: 4, end: 2),
                          child: MoonFace(radius: 22),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    SettingsSectionLabel(label: l10n.general),
                    gap,
                    SettingsCard(
                      gap: 10,
                      children: [
                        SettingsInlineRow<LanguageChoice>(
                          icon: NunuGlyph.globe,
                          label: l10n.language,
                          value: languageValue,
                          width: 190,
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
                        SettingsInlineRow<ThemeChoice>(
                          icon: NunuGlyph.theme,
                          label: l10n.theme,
                          value: settings.theme,
                          width: 210,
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
                    gap,
                    SettingsSectionLabel(label: l10n.alerts),
                    gap,
                    SettingsCard(
                      gap: 8,
                      vertical: 10,
                      bottom: 8,
                      children: [
                        SettingsRowLabel(
                          icon: NunuGlyph.soundBars,
                          label: l10n.cryingSensitivity,
                        ),
                        SegmentedControl<SensitivityLevel>(
                          value: settings.cry,
                          items: _sensitivityItems(l10n),
                          onChanged: onCry,
                          semanticLabel: l10n.cryingSensitivity,
                        ),
                        SettingsRowLabel(
                          icon: NunuGlyph.pulse,
                          label: l10n.movementSensitivity,
                        ),
                        SegmentedControl<SensitivityLevel>(
                          value: settings.move,
                          items: _sensitivityItems(l10n),
                          onChanged: onMove,
                          semanticLabel: l10n.movementSensitivity,
                        ),
                      ],
                    ),
                    gap,
                    SettingsSectionLabel(label: l10n.monitoring),
                    gap,
                    SettingsCard(
                      gap: 10,
                      children: [
                        SettingsSwitchRow(
                          icon: NunuGlyph.moon,
                          title: l10n.automaticNightMode,
                          value: settings.autoNight,
                          onChanged: onAutoNight,
                        ),
                        SettingsSwitchRow(
                          icon: NunuGlyph.pip,
                          title: l10n.floatingWindowOnExit,
                          value: settings.floatingWindow,
                          onChanged: onFloatingWindow,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SettingsPrivacyRow(
                      label: l10n.privacy,
                      onPressed: onPrivacy,
                    ),
                  ],
                ),
              ),
            ],
          );
        },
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
