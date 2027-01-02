import 'dart:io';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get_it/get_it.dart';
import 'package:nunu_native/nunu_native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/baby/data/baby_session_repository_impl.dart';
import '../../features/baby/data/webrtc_baby_capture.dart';
import '../../features/baby/domain/baby_session_repository.dart';
import '../../features/baby/domain/cry_judge.dart';
import '../../features/parent/data/local_parent_alerts.dart';
import '../../features/parent/data/parent_session_repository_impl.dart';
import '../../features/parent/domain/parent_session_repository.dart';
import '../../features/session/data/discovery_repository_impl.dart';
import '../../features/session/data/webrtc_peer_media.dart';
import '../../features/session/domain/discovery_repository.dart';
import '../../features/settings/data/settings_repository_impl.dart';
import '../../features/settings/domain/settings_repository.dart';
import '../../features/settings/presentation/bloc/settings_cubit.dart';
import '../../features/spike/spike_session.dart';
import '../diagnostics/diagnostics_log.dart';
import '../permissions/app_permissions.dart';
import '../time/clock.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies() async {
  getIt.registerSingleton<Clock>(const SystemClock());
  getIt.registerSingleton<NunuNative>(MethodChannelNunuNative());
  getIt<NunuNative>().events.listen((event) {
    if (event is PipNote) DiagnosticsLog.add(event.line);
  });
  final prefs = await SharedPreferences.getInstance();
  getIt.registerSingleton<SettingsRepository>(SettingsRepositoryImpl(prefs));

  final parentDiscovery = DiscoveryRepositoryImpl();
  final babyDiscovery = DiscoveryRepositoryImpl();
  getIt.registerSingleton<DiscoveryRepository>(parentDiscovery);

  final alerts = LocalParentAlerts();
  getIt.registerSingleton<LocalParentAlerts>(alerts);
  final parent = ParentSessionRepositoryImpl(
    clock: getIt<Clock>(),
    native: getIt<NunuNative>(),
    discovery: parentDiscovery,
    mediaFactory: ({localStream}) => WebrtcPeerMedia(clock: getIt<Clock>()),
    alerts: alerts,
    settings: null,
  );
  getIt.registerSingleton<ParentSessionRepository>(parent);
  getIt.registerSingleton<BabySessionRepository>(
    BabySessionRepositoryImpl(
      clock: getIt<Clock>(),
      native: getIt<NunuNative>(),
      discovery: babyDiscovery,
      capture: WebrtcBabyCapture(
        getIt<NunuNative>(),
        clock: getIt<Clock>(),
      ),
      mediaFactory: ({localStream}) => WebrtcPeerMedia(
        localStream: localStream is MediaStream ? localStream : null,
        clock: getIt<Clock>(),
      ),
      cryPlatform: Platform.isIOS ? CryPlatform.ios : CryPlatform.android,
      mediaAllowed: requestBabyMedia,
    ),
  );

  final settings = SettingsCubit(
    getIt<SettingsRepository>(),
    onChanged: parent.updateSettings,
  );
  await settings.load();
  parent.updateSettings(settings.state);
  getIt.registerSingleton<SettingsCubit>(settings);
  getIt.registerLazySingleton<SpikeSession>(
    () => SpikeSession(getIt<NunuNative>()),
  );
}
