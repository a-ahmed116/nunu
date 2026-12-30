import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/time/clock.dart';
import '../../session/data/native_guard.dart';
import '../../session/domain/event_kind.dart';
import '../../session/domain/fault_kind.dart';
import '../../session/domain/link_state.dart';
import '../../settings/domain/app_settings.dart';
import '../domain/alert_limiter.dart';
import '../domain/battery_alerts.dart';
import '../domain/watchdog.dart';
import 'parent_alerts.dart';

class ParentAlarms {
  ParentAlarms({
    required this.clock,
    required this.native,
    required this.alerts,
    AppSettings? settings,
  })  : settings = settings ?? AppSettings.defaults(),
        watchdog = Watchdog(clock),
        limiter = AlertLimiter(clock);

  final Clock clock;
  final NunuNative native;
  final ParentAlerts alerts;
  AppSettings settings;
  final Watchdog watchdog;
  final AlertLimiter limiter;

  StreamSubscription<WatchdogSnapshot>? _watch;
  var inFront = true;
  var cleanEnd = false;
  var sirenPlaying = false;
  var firedBattery = <int>[];
  void Function()? onChange;

  void start() {
    watchdog.stop();
    cleanEnd = false;
    limiter.reset();
    firedBattery = [];
    watchdog.start();
    unawaited(_watch?.cancel());
    _watch = watchdog.changes.listen((_) {
      unawaited(_onWatch());
      onChange?.call();
    });
  }

  Future<void> _onWatch() async {
    if (cleanEnd) {
      if (sirenPlaying) {
        sirenPlaying = false;
        await guardNativeVoid(native.stopSiren);
      }
      return;
    }
    final need = watchdog.snapshot.sirenNeeded;
    if (need && !sirenPlaying) {
      sirenPlaying = true;
      await guardNativeVoid(() => native.play(NunuSound.siren));
      if (!inFront) {
        await guardNative(() => alerts.notify(ParentAlertKind.fault, _faultText()));
      }
    }
    if (!need && sirenPlaying) {
      sirenPlaying = false;
      await guardNativeVoid(native.stopSiren);
    }
  }

  String _faultText() {
    final texts = _texts();
    final faults = watchdog.snapshot.faults;
    if (faults.contains(FaultKind.lost)) return texts.lost;
    if (faults.contains(FaultKind.camera)) return texts.cameraStopped;
    if (faults.contains(FaultKind.mic)) return texts.microphoneStopped;
    return texts.lost;
  }

  AppLocalizations _texts() {
    final language = settings.language;
    final locale = language == LanguageChoice.en
        ? const Locale('en')
        : const Locale('ar');
    return lookupAppLocalizations(locale);
  }

  void setLink(LinkState state) => watchdog.setLink(state);

  void receiveStatus({required bool camera, required bool mic}) {
    watchdog.receiveStatus(faultsFromStatus(camera: camera, mic: mic));
  }

  Future<void> onBattery(double? level, bool charging) async {
    final result = evaluateBatteryAlert(firedBattery, level, charging);
    firedBattery = List<int>.from(result.fired);
    if (result.alert == null) return;
    await guardNativeVoid(() => native.play(NunuSound.battery));
    if (!inFront) {
      await guardNative(
        () => alerts.notify(
          ParentAlertKind.battery,
          _texts().notifyBattery(result.alert!),
        ),
      );
    }
  }

  Future<void> onEvent(EventKind kind) async {
    if (!limiter.allow(kind)) return;
    await guardNativeVoid(() => native.play(NunuSound.chime));
    if (inFront) return;
    final texts = _texts();
    final body = switch (kind) {
      EventKind.cry => texts.crying,
      EventKind.move => texts.movement,
      EventKind.wake => texts.mayBeAwake,
    };
    final alertKind = switch (kind) {
      EventKind.cry => ParentAlertKind.cry,
      EventKind.move => ParentAlertKind.move,
      EventKind.wake => ParentAlertKind.wake,
    };
    await guardNative(() => alerts.notify(alertKind, body));
  }

  Future<void> stopAlarm() async {
    watchdog.acknowledge();
    await guardNativeVoid(native.stopSiren);
    sirenPlaying = false;
  }

  void markClean() {
    cleanEnd = true;
    watchdog.stop();
    unawaited(guardNativeVoid(native.stopSiren));
    sirenPlaying = false;
  }

  void markLostSession() {
    watchdog.receiveFault(FaultKind.lost);
  }

  Future<void> close() async {
    await _watch?.cancel();
    _watch = null;
    watchdog.stop();
    await guardNativeVoid(native.stopSiren);
    sirenPlaying = false;
  }
}
