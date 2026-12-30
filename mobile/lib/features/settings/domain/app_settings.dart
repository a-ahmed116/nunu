import 'package:freezed_annotation/freezed_annotation.dart';

import '../../session/domain/sensitivity_level.dart';

part 'app_settings.freezed.dart';

enum ThemeChoice { auto, dark, light }

enum LanguageChoice { system, ar, en }

@freezed
abstract class AppSettings with _$AppSettings {
  const factory AppSettings({
    required LanguageChoice language,
    required ThemeChoice theme,
    required SensitivityLevel cry,
    required SensitivityLevel move,
    required bool autoNight,
    required bool floatingWindow,
  }) = _AppSettings;

  factory AppSettings.defaults() => const AppSettings(
        language: LanguageChoice.system,
        theme: ThemeChoice.auto,
        cry: SensitivityLevel.medium,
        move: SensitivityLevel.low,
        autoNight: true,
        floatingWindow: true,
      );
}
