import 'package:get_it/get_it.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../features/settings/presentation/bloc/settings_cubit.dart';
import '../../features/spike/spike_session.dart';
import '../time/clock.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  getIt.registerSingleton<Clock>(const SystemClock());
  getIt.registerSingleton<NunuNative>(MethodChannelNunuNative());
  getIt.registerLazySingleton<SettingsCubit>(SettingsCubit.new);
  getIt.registerLazySingleton<SpikeSession>(
    () => SpikeSession(getIt<NunuNative>()),
  );
}
