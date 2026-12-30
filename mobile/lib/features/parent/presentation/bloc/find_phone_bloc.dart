import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../session/domain/discovery_fault.dart';
import '../../../session/domain/discovery_repository.dart';
import '../../../session/domain/nearby_phone.dart';
import '../../domain/parent_session_repository.dart';
import 'find_phone_event.dart';
import 'find_phone_state.dart';

class FindPhoneBloc extends Bloc<FindPhoneEvent, FindPhoneState> {
  FindPhoneBloc({
    required this.session,
    required this.discovery,
  }) : super(const FindPhoneState.searching()) {
    on<FindPhoneStarted>(_onStarted);
    on<FindPhoneConnectPressed>(_onConnect);
    on<FindPhoneRetryPressed>(_onRetry);
    on<FindPhoneScanJoined>(_onScan);
    on<FindPhonePhonesSeen>(_onPhones);
    on<FindPhoneFaultSeen>(_onFault);
    on<FindPhoneSessionChanged>(_onSnapshot);
  }

  final ParentSessionRepository session;
  final DiscoveryRepository discovery;
  StreamSubscription<List<NearbyPhone>>? _phones;
  StreamSubscription<DiscoveryFault?>? _faults;
  StreamSubscription<ParentSessionSnapshot>? _snapshots;
  NearbyPhone? _target;
  var _phonesNow = const <NearbyPhone>[];

  Future<void> _onStarted(
    FindPhoneStarted event,
    Emitter<FindPhoneState> emit,
  ) async {
    await _phones?.cancel();
    await _faults?.cancel();
    await _snapshots?.cancel();
    _phones = session.phones.listen(
      (phones) => add(FindPhoneEvent.phonesSeen(phones: phones)),
    );
    _faults = discovery.faults.listen(
      (fault) => add(FindPhoneEvent.faultSeen(fault: fault)),
    );
    _snapshots = session.snapshots.listen(
      (_) => add(const FindPhoneEvent.sessionChanged()),
    );
    await session.startFind();
    _phonesNow = discovery.current;
    _showBrowse(emit);
    if (discovery.fault == DiscoveryFault.policyDenied) {
      emit(const FindPhoneState.networkBlocked());
    }
  }

  Future<void> _onConnect(
    FindPhoneConnectPressed event,
    Emitter<FindPhoneState> emit,
  ) async {
    if (event.phone.busy) return;
    await _connect(event.phone, emit);
  }

  Future<void> _onRetry(
    FindPhoneRetryPressed event,
    Emitter<FindPhoneState> emit,
  ) async {
    if (state is FindPhoneNetworkBlocked) {
      emit(const FindPhoneState.searching());
      await session.startFind();
      return;
    }
    final target = _target;
    if (target == null) {
      _showBrowse(emit);
      return;
    }
    NearbyPhone found = target;
    for (final phone in _phonesNow) {
      if (phone.id == target.id) found = phone;
    }
    await _connect(found, emit);
  }

  Future<void> _onScan(
    FindPhoneScanJoined event,
    Emitter<FindPhoneState> emit,
  ) async {
    await _connect(
      NearbyPhone(
        id: event.target.id,
        name: event.target.name,
        busy: false,
        addresses: event.target.addresses,
        port: event.target.port,
      ),
      emit,
    );
  }

  void _onPhones(FindPhonePhonesSeen event, Emitter<FindPhoneState> emit) {
    _phonesNow = event.phones;
    if (state is FindPhoneConnecting || state is FindPhoneUnreachable) return;
    if (state is FindPhoneNetworkBlocked) return;
    _showBrowse(emit);
  }

  void _onFault(FindPhoneFaultSeen event, Emitter<FindPhoneState> emit) {
    if (event.fault == DiscoveryFault.policyDenied) {
      emit(const FindPhoneState.networkBlocked());
      return;
    }
    if (event.fault == null && state is FindPhoneNetworkBlocked) {
      _showBrowse(emit);
    }
  }

  void _onSnapshot(FindPhoneSessionChanged event, Emitter<FindPhoneState> emit) {
    final target = _target;
    if (target == null) return;
    _showConnectEnd(target, emit);
  }

  Future<void> _connect(NearbyPhone phone, Emitter<FindPhoneState> emit) async {
    _target = phone;
    emit(FindPhoneState.connecting(phone: phone));
    await session.connect(phone);
    _showConnectEnd(phone, emit);
  }

  void _showConnectEnd(NearbyPhone phone, Emitter<FindPhoneState> emit) {
    final snap = session.snapshot;
    if (snap.phase == ParentPhase.ended &&
        snap.endReason == ParentEndReason.full) {
      _target = null;
      _showBrowse(emit);
      return;
    }
    if (snap.phase == ParentPhase.unreachable ||
        snap.phase == ParentPhase.ended) {
      emit(FindPhoneState.unreachable(phone: phone));
    }
  }

  void _showBrowse(Emitter<FindPhoneState> emit) {
    if (_phonesNow.isEmpty) {
      emit(const FindPhoneState.searching());
    } else {
      emit(FindPhoneState.nearby(phones: List<NearbyPhone>.from(_phonesNow)));
    }
  }

  @override
  Future<void> close() async {
    await _phones?.cancel();
    await _faults?.cancel();
    await _snapshots?.cancel();
    if (session.snapshot.phase == ParentPhase.live) {
      await session.stopFind();
    } else {
      await session.end();
    }
    return super.close();
  }
}
