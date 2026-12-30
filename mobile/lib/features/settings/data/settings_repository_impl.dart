import 'package:shared_preferences/shared_preferences.dart';

import '../../session/domain/sensitivity_level.dart';
import '../domain/app_settings.dart';
import '../domain/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<AppSettings> load() async {
    final defaults = AppSettings.defaults();
    return AppSettings(
      language: _enum(_prefs.getString('language'), LanguageChoice.values) ??
          defaults.language,
      theme:
          _enum(_prefs.getString('theme'), ThemeChoice.values) ?? defaults.theme,
      cry: _enum(_prefs.getString('cry'), SensitivityLevel.values) ??
          defaults.cry,
      move: _enum(_prefs.getString('move'), SensitivityLevel.values) ??
          defaults.move,
      autoNight: _prefs.getBool('autoNight') ?? defaults.autoNight,
      floatingWindow:
          _prefs.getBool('floatingWindow') ?? defaults.floatingWindow,
    );
  }

  @override
  Future<void> save(AppSettings settings) async {
    await _prefs.setString('language', settings.language.name);
    await _prefs.setString('theme', settings.theme.name);
    await _prefs.setString('cry', settings.cry.name);
    await _prefs.setString('move', settings.move.name);
    await _prefs.setBool('autoNight', settings.autoNight);
    await _prefs.setBool('floatingWindow', settings.floatingWindow);
  }

  T? _enum<T extends Enum>(String? name, List<T> values) {
    if (name == null) return null;
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }
}
