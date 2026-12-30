import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/settings/data/settings_repository_impl.dart';
import 'package:nunu/features/settings/domain/app_settings.dart';
import 'package:nunu/features/settings/domain/settings_repository.dart';
import 'package:nunu/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('load reads saved settings and bad values fall back', () async {
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      'theme': 'dark',
      'cry': 'high',
      'move': 'nope',
      'autoNight': false,
    });
    final prefs = await SharedPreferences.getInstance();
    final loaded = await SettingsRepositoryImpl(prefs).load();
    expect(loaded.language, LanguageChoice.en);
    expect(loaded.theme, ThemeChoice.dark);
    expect(loaded.cry, SensitivityLevel.high);
    expect(loaded.move, SensitivityLevel.low);
    expect(loaded.autoNight, isFalse);
    expect(loaded.floatingWindow, isTrue);
  });

  blocTest<SettingsCubit, AppSettings>(
    'saving cry writes it and emits the new settings',
    build: () {
      SharedPreferences.setMockInitialValues({});
      return SettingsCubit(_Repo());
    },
    act: (cubit) => cubit.setCry(SensitivityLevel.high),
    expect: () => [
      AppSettings.defaults().copyWith(cry: SensitivityLevel.high),
    ],
  );
}

class _Repo implements SettingsRepository {
  AppSettings current = AppSettings.defaults();

  @override
  Future<AppSettings> load() async => current;

  @override
  Future<void> save(AppSettings settings) async {
    current = settings;
  }
}
