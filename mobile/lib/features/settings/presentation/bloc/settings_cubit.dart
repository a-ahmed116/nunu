import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/app_settings.dart';
import '../../domain/settings_repository.dart';
import '../../../session/domain/sensitivity_level.dart';

class SettingsCubit extends Cubit<AppSettings> {
  SettingsCubit(this._repository, {this.onChanged})
      : super(AppSettings.defaults());

  final SettingsRepository _repository;
  final void Function(AppSettings settings)? onChanged;

  Future<void> load() async {
    emit(await _repository.load());
  }

  Future<void> setLanguage(LanguageChoice language) =>
      _save(state.copyWith(language: language));

  Future<void> setTheme(ThemeChoice theme) =>
      _save(state.copyWith(theme: theme));

  Future<void> setCry(SensitivityLevel cry) => _save(state.copyWith(cry: cry));

  Future<void> setMove(SensitivityLevel move) =>
      _save(state.copyWith(move: move));

  Future<void> setAutoNight(bool autoNight) =>
      _save(state.copyWith(autoNight: autoNight));

  Future<void> setFloatingWindow(bool floatingWindow) =>
      _save(state.copyWith(floatingWindow: floatingWindow));

  Future<void> _save(AppSettings next) async {
    emit(next);
    await _repository.save(next);
    onChanged?.call(next);
  }
}
