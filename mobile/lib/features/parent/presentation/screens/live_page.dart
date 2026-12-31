import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:go_router/go_router.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../settings/domain/app_settings.dart';

import '../../../../core/diagnostics/diagnostics_log.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/widgets/always_dark.dart';
import '../../../../core/widgets/video_surface.dart';
import '../../../../core/widgets/watch_screen.dart';
import '../../../settings/presentation/bloc/settings_cubit.dart';
import '../../domain/parent_session_repository.dart';
import '../bloc/live_bloc.dart';
import '../bloc/live_event.dart';
import '../bloc/live_state.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/widgets/end_sheet.dart';
import '../widgets/live_log_sheet.dart';
import '../widgets/live_pip_content.dart';
import 'live_view.dart';

class LivePage extends StatefulWidget {
  const LivePage({super.key});

  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> with WidgetsBindingObserver {
  late final LiveBloc _bloc;
  StreamSubscription<NativeEvent>? _native;
  StreamSubscription<ParentSessionSnapshot>? _session;
  StreamSubscription<AppSettings>? _settings;
  Timer? _logClock;
  final _videoKey = GlobalKey();
  var _now = DateTime.now();
  var _alarmOn = false;
  var _inWindow = false;
  var _attached = false;
  var _left = false;
  var _pictureReady = false;
  var _pipWatch = 0;
  bool? _askedPip;
  String? _attachedTrack;
  PipRim? _rim;
  Future<void> _windowWork = Future<void>.value();

  ParentSessionRepository get _sessionRepo => getIt<ParentSessionRepository>();

  Clock get _clock => getIt<Clock>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _now = _clock.now();
    _sessionRepo.setAppInFront(true);
    _bloc = LiveBloc(session: _sessionRepo, clock: _clock)
      ..add(const LiveEvent.started());
    _native = getIt<NunuNative>().events.listen((event) {
      if (event is PipFailed) DiagnosticsLog.add('window failed ${event.reason}');
      if (event is PipChanged && mounted) {
        DiagnosticsLog.add('window mode ${event.active}');
        unawaited(_syncPipMode());
      }
    });
    _session = _sessionRepo.snapshots.listen((_) {
      _queueWindow(_syncWindow);
      unawaited(_syncRim());
    });
    _settings = getIt<SettingsCubit>().stream.listen((_) {
      _queueWindow(_syncWindow);
    });
    _queueWindow(_syncWindow);
  }

  void _queueWindow(Future<void> Function() work) {
    _windowWork = _windowWork.then((_) => work()).catchError((Object error) {
      DiagnosticsLog.add('window work failed $error');
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final front = state == AppLifecycleState.resumed;
    _sessionRepo.setAppInFront(front);
    DiagnosticsLog.add('live life $state');
    unawaited(_syncPipMode());
    unawaited(_watchPip());
  }

  Future<void> _watchPip() async {
    final token = ++_pipWatch;
    for (var i = 0; mounted && token == _pipWatch && (i < 50 || _inWindow); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!mounted || token != _pipWatch) return;
      await _syncPipMode();
    }
  }

  Future<void> _syncWindow() async {
    final live = _sessionRepo.snapshot.phase == ParentPhase.live;
    final floating = getIt<SettingsCubit>().state.floatingWindow;
    final trackId = _trackId();
    if (!live || !floating || trackId == null || !_pictureReady) {
      if (_attached) {
        await getIt<NunuNative>().detachPip();
        _attached = false;
        _attachedTrack = null;
      }
      return;
    }
    if (_attached && _attachedTrack == trackId) return;
    if (_attached) {
      await getIt<NunuNative>().detachPip();
      _attached = false;
    }
    final supported = await getIt<NunuNative>().isPipSupported();
    DiagnosticsLog.add('window supported $supported');
    final ok = await _sessionRepo.attachWindow(
      remoteTrackId: trackId,
      autoEnter: true,
    );
    DiagnosticsLog.add('window attached $ok');
    if (!ok) return;
    _attached = true;
    _attachedTrack = trackId;
    await _syncPipMode();
  }

  Future<void> _syncPipMode() async {
    final active = await getIt<NunuNative>().isPipActive();
    if (!mounted) return;
    if (_askedPip != active) {
      _askedPip = active;
      DiagnosticsLog.add('window ask $active');
    }
    _setWindow(active);
  }

  void _setWindow(bool active) {
    if (active) _reveal();
    if (_inWindow == active) return;
    setState(() => _inWindow = active);
  }

  Future<void> _syncRim() async {
    final status = _bloc.state.status;
    final rim = switch (status) {
      LiveStatus.crying => PipRim.crying,
      LiveStatus.lost ||
      LiveStatus.cameraStopped ||
      LiveStatus.microphoneStopped => PipRim.lost,
      _ => PipRim.quiet,
    };
    if (_rim == rim) return;
    _rim = rim;
    try {
      await getIt<NunuNative>().setPipRim(rim);
    } catch (_) {}
  }

  String? _trackId() {
    final stream = _sessionRepo.snapshot.remoteStream;
    if (stream is! MediaStream) return null;
    final tracks = stream.getVideoTracks();
    if (tracks.isEmpty) return null;
    return tracks.first.id;
  }

  void _syncLogClock(LiveOverlay overlay) {
    if (overlay == LiveOverlay.sheet) {
      _now = _clock.now();
      _logClock ??= _clock.periodic(const Duration(minutes: 1), () {
        if (!mounted) return;
        setState(() => _now = _clock.now());
      });
      return;
    }
    _logClock?.cancel();
    _logClock = null;
  }

  void _leave(LiveState state) {
    if (_left || state.ended == null) return;
    _left = true;
    final user = state.ended == ParentEndReason.user;
    context.go(user ? RouteNames.role : RouteNames.parent);
  }

  void _reveal() {
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) return;
    Navigator.of(context).popUntil((candidate) => candidate == route);
  }

  Widget _video() {
    return VideoSurface(
      key: _videoKey,
      stream: _sessionRepo.snapshot.remoteStream,
      onFirstFrame: () {
        _bloc.add(const LiveEvent.firstFrame());
        _pictureReady = true;
        _queueWindow(_syncWindow);
      },
    );
  }

  Widget? _sheet(LiveState state) {
    return switch (state.overlay) {
      LiveOverlay.sheet => LiveLogSheet(
        log: state.log,
        now: _now,
        onClose: () => _bloc.add(const LiveEvent.keepWatching()),
        onSettings: () => context.push(RouteNames.settings),
      ),
      LiveOverlay.confirm => EndSheet(
        body: AppLocalizations.of(context).endBody,
        onConfirm: () => _bloc.add(const LiveEvent.endConfirmed()),
        onKeep: () => _bloc.add(const LiveEvent.keepWatching()),
      ),
      LiveOverlay.none => null,
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pipWatch += 1;
    _logClock?.cancel();
    unawaited(_native?.cancel());
    unawaited(_session?.cancel());
    unawaited(_settings?.cancel());
    unawaited(getIt<NunuNative>().detachPip());
    unawaited(_bloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WatchScreen(
      child: BlocProvider.value(
        value: _bloc,
        child: BlocConsumer<LiveBloc, LiveState>(
          listener: (context, state) {
            _leave(state);
            if (state.alarmOn && !_alarmOn) _reveal();
            _alarmOn = state.alarmOn;
            _syncLogClock(state.overlay);
          },
          builder: (context, state) {
            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                if (state.overlay != LiveOverlay.none) {
                  _bloc.add(const LiveEvent.keepWatching());
                } else {
                  _bloc.add(const LiveEvent.endPressed());
                }
              },
              child: _inWindow
                  ? AlwaysDark(
                      child: LivePipContent(
                        status: state.status,
                        video: _video(),
                      ),
                    )
                  : LiveView(
                      state: state,
                      level: _sessionRepo.level,
                      video: _video(),
                      onPictureTap: () =>
                          _bloc.add(const LiveEvent.pictureTapped()),
                      onSound: () => _bloc.add(const LiveEvent.soundToggled()),
                      onFlash: () => _bloc.add(const LiveEvent.flashToggled()),
                      onFlashLevel: (level) =>
                          _bloc.add(LiveEvent.flashLevel(level)),
                      onNight: () => _bloc.add(const LiveEvent.nightToggled()),
                      onSheet: () => _bloc.add(const LiveEvent.sheetOpened()),
                      onClose: () => _bloc.add(const LiveEvent.endPressed()),
                      onStopAlarm: () =>
                          _bloc.add(const LiveEvent.alarmStopped()),
                      onSheetClose: () =>
                          _bloc.add(const LiveEvent.keepWatching()),
                      sheet: _sheet(state),
                    ),
            );
          },
        ),
      ),
    );
  }
}
