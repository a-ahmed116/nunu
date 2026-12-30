import 'package:get_it/get_it.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/settings/data/settings_repository_impl.dart';
import '../../features/settings/domain/settings_repository.dart';
import '../../features/settings/presentation/bloc/settings_cubit.dart';
import '../../features/spike/spike_session.dart';
import '../time/clock.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  getIt.registerSingleton<Clock>(const SystemClock());
  getIt.registerSingleton<NunuNative>(MethodChannelNunuNative());
  final prefs = await SharedPreferences.getInstance();
  getIt.registerSingleton<SettingsRepository>(SettingsRepositoryImpl(prefs));
  final settings = SettingsCubit(getIt<SettingsRepository>());
  await settings.load();
  getIt.registerSingleton<SettingsCubit>(settings);
  getIt.registerLazySingleton<SpikeSession>(
    () => SpikeSession(getIt<NunuNative>()),
  );
}
