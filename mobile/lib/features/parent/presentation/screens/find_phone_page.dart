import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/permissions/app_permissions.dart';
import '../../../../core/router/route_names.dart';
import '../../../session/domain/discovery_repository.dart';
import '../../domain/parent_session_repository.dart';
import '../bloc/find_phone_bloc.dart';
import '../bloc/find_phone_event.dart';
import '../bloc/find_phone_state.dart';
import 'find_phone_view.dart';

class FindPhoneScope extends StatefulWidget {
  const FindPhoneScope({super.key, required this.child});

  final Widget child;

  @override
  State<FindPhoneScope> createState() => _FindPhoneScopeState();
}

class _FindPhoneScopeState extends State<FindPhoneScope> {
  late final FindPhoneBloc _bloc;
  StreamSubscription<ParentSessionSnapshot>? _live;

  @override
  void initState() {
    super.initState();
    unawaited(askParentNotificationsOnce());
    final session = getIt<ParentSessionRepository>();
    _bloc = FindPhoneBloc(
      session: session,
      discovery: getIt<DiscoveryRepository>(),
    )..add(const FindPhoneEvent.started());
    _live = session.snapshots.listen((snapshot) {
      if (!mounted) return;
      if (snapshot.phase == ParentPhase.live) {
        context.go(RouteNames.parentLive);
      }
    });
    if (session.snapshot.phase == ParentPhase.live) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(RouteNames.parentLive);
      });
    }
  }

  @override
  void dispose() {
    unawaited(_live?.cancel());
    unawaited(_bloc.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(value: _bloc, child: widget.child);
  }
}

class FindPhonePage extends StatelessWidget {
  const FindPhonePage({super.key});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<FindPhoneBloc>();
    return BlocBuilder<FindPhoneBloc, FindPhoneState>(
      builder: (context, state) {
        return FindPhoneView(
          state: state,
          onBack: () => context.go(RouteNames.role),
          onConnect: (phone) =>
              bloc.add(FindPhoneEvent.connectPressed(phone: phone)),
          onQr: () => context.push(RouteNames.parentScan),
          onRetry: () => bloc.add(const FindPhoneEvent.retryPressed()),
          onOpenSettings: () => getIt<NunuNative>().openAppSettings(),
        );
      },
    );
  }
}
