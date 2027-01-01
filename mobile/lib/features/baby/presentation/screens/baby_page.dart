import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/l10n/generated/app_localizations.dart';
import '../../../../core/router/route_names.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/time/clock.dart';
import '../../../../core/widgets/end_sheet.dart';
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
  var _asking = false;
  final _previewKey = GlobalKey();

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
    } else if (_bloc.state.phase == BabyPhase.noMic) {
      _bloc.add(const BabyEvent.micRetried());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_bloc.close());
    super.dispose();
  }

  void _back(BabyPhase phase) {
    switch (phase) {
      case BabyPhase.live:
        _askEnd();
      case BabyPhase.dim:
        _bloc.add(const BabyEvent.tapped());
      case BabyPhase.qr:
        _bloc.add(const BabyEvent.qrHidden());
      case BabyPhase.waiting || BabyPhase.noMic || BabyPhase.blocked:
        context.go(RouteNames.role);
    }
  }

  Future<void> _askEnd() async {
    if (_asking) return;
    _asking = true;
    final l10n = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.transparent,
      barrierColor: AppColors.veil.withValues(alpha: 0.55),
      isScrollControlled: true,
      builder: (sheetContext) {
        return EndSheet(
          body: l10n.babyEndBody,
          onConfirm: () {
            Navigator.pop(sheetContext);
            context.go(RouteNames.role);
          },
          onKeep: () => Navigator.pop(sheetContext),
        );
      },
    );
    _asking = false;
  }

  @override
  Widget build(BuildContext context) {
    final session = getIt<BabySessionRepository>();
    return WatchScreen(
      child: BlocProvider.value(
        value: _bloc,
        child: BlocBuilder<BabyBloc, BabyState>(
          builder: (context, state) {
            final held =
                state.phase == BabyPhase.live ||
                state.phase == BabyPhase.dim ||
                state.phase == BabyPhase.qr;
            return PopScope(
              canPop: !held,
              onPopInvokedWithResult: (didPop, _) {
                if (didPop) return;
                _back(state.phase);
              },
              child: BabyView(
                state: state,
                cameraOk: state.cameraOk,
                preview:
                    state.phase == BabyPhase.waiting ||
                        state.phase == BabyPhase.qr ||
                        state.phase == BabyPhase.live
                    ? VideoSurface(
                        key: _previewKey,
                        stream: session.previewStream,
                        early: true,
                        onFirstFrame: session.notePicture,
                      )
                    : null,
                onBack: () => _back(state.phase),
                onQr: () => _bloc.add(const BabyEvent.qrShown()),
                onHideQr: () => _bloc.add(const BabyEvent.qrHidden()),
                onEnd: () => _bloc.add(const BabyEvent.endPressed()),
                onTap: () => _bloc.add(const BabyEvent.tapped()),
                onShowCamera: () => _bloc.add(const BabyEvent.tapped()),
                onOpenSettings: () => getIt<NunuNative>().openAppSettings(),
                onRetry: () => _bloc.add(const BabyEvent.started()),
                onRetryMic: () => _bloc.add(const BabyEvent.micRetried()),
                onSkipMic: () => _bloc.add(const BabyEvent.micSkipped()),
              ),
            );
          },
        ),
      ),
    );
  }
}
