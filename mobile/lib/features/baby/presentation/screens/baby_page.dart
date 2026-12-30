import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/widgets/video_surface.dart';
import '../../../../core/widgets/watch_screen.dart';
import '../../domain/baby_session_repository.dart';
import '../bloc/baby_bloc.dart';
import '../bloc/baby_event.dart';
import '../bloc/baby_state.dart';
import 'baby_view.dart';

class BabyPage extends StatefulWidget {
  const BabyPage({super.key});

  @override
  State<BabyPage> createState() => _BabyPageState();
}

class _BabyPageState extends State<BabyPage> with WidgetsBindingObserver {
  late final BabyBloc _bloc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _bloc = BabyBloc(
      session: getIt<BabySessionRepository>(),
      clock: getIt<Clock>(),
    )..add(const BabyEvent.started());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final session = getIt<BabySessionRepository>();
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      session.setInFront(false);
      return;
    }
    if (state != AppLifecycleState.resumed) return;
    session.setInFront(true);
    if (_bloc.state.phase == BabyPhase.blocked) {
      _bloc.add(const BabyEvent.started());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_bloc.close());
    super.dispose();
  }

  void _back(BabyPhase phase) {
    if (phase == BabyPhase.live || phase == BabyPhase.dim) return;
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final session = getIt<BabySessionRepository>();
    return WatchScreen(
      child: BlocProvider.value(
        value: _bloc,
        child: BlocBuilder<BabyBloc, BabyState>(
          builder: (context, state) {
            return PopScope(
              canPop:
                  state.phase != BabyPhase.live && state.phase != BabyPhase.dim,
              child: BabyView(
                state: state,
                preview: state.phase == BabyPhase.live
                    ? VideoSurface(stream: session.previewStream)
                    : null,
                onBack: () => _back(state.phase),
                onQr: () => _bloc.add(const BabyEvent.qrShown()),
                onHideQr: () => _bloc.add(const BabyEvent.qrHidden()),
                onEnd: () => _bloc.add(const BabyEvent.endPressed()),
                onTap: () => _bloc.add(const BabyEvent.tapped()),
                onShowCamera: () => _bloc.add(const BabyEvent.tapped()),
                onOpenSettings: () => getIt<NunuNative>().openAppSettings(),
                onRetry: () => _bloc.add(const BabyEvent.started()),
              ),
            );
          },
        ),
      ),
    );
  }
}
