import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:nunu/features/parent/domain/parent_session_repository.dart';
import 'package:nunu/features/session/domain/fault_kind.dart';

Future<void> waitUntil(
  WidgetTester tester,
  bool Function() ready,
  Duration timeout, {
  String Function()? label,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail(label?.call() ?? 'timeout');
    }
    await tester.pump(const Duration(milliseconds: 50));
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

Future<int> inboundFrames(RTCPeerConnection? pc) async {
  if (pc == null) return 0;
  final reports = await pc.getStats();
  var total = 0;
  for (final report in reports) {
    if (report.type != 'inbound-rtp') continue;
    final values = report.values;
    final media = values['kind'] ?? values['mediaType'];
    if (media != 'video') continue;
    total += (values['framesReceived'] as num?)?.toInt() ?? 0;
  }
  return total;
}

class AlarmRecorder {
  AlarmRecorder(this.session);

  final ParentSessionRepository session;
  final changes = <String>[];
  StreamSubscription<ParentSessionSnapshot>? _sub;
  var allowExpected = false;
  bool? _siren;
  List<FaultKind> _faults = const [];

  void start() {
    final snap = session.snapshot;
    _siren = snap.sirenNeeded;
    _faults = List<FaultKind>.of(snap.faults);
    _sub = session.snapshots.listen(_take);
  }

  void check() {
    if (allowExpected) return;
    final unexpected = [
      for (final line in changes)
        if (!line.contains(' expected')) line,
    ];
    if (unexpected.isEmpty) return;
    fail('alarm the test did not cause: ${unexpected.join('; ')}');
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }

  void _take(ParentSessionSnapshot snap) {
    final sirenChanged = _siren != snap.sirenNeeded;
    final faultsChanged = !listEquals(_faults, snap.faults);
    if (!sirenChanged && !faultsChanged) return;
    final time = DateTime.now().toIso8601String();
    final tag = allowExpected ? ' expected' : '';
    if (sirenChanged) {
      final line = '$time sirenNeeded=${snap.sirenNeeded}$tag';
      changes.add(line);
      debugPrint(line);
    }
    if (faultsChanged) {
      final line = '$time faults=${snap.faults}$tag';
      changes.add(line);
      debugPrint(line);
    }
    _siren = snap.sirenNeeded;
    _faults = List<FaultKind>.of(snap.faults);
    check();
  }
}
