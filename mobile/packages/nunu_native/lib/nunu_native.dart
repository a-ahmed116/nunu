import 'dart:async';

import 'package:flutter/services.dart';

enum MonitorRole { baby, parent }

enum NunuSound { siren, chime, battery }

enum PipRim { quiet, crying, lost, none }

sealed class NativeEvent {}

final class PipChanged extends NativeEvent {
  PipChanged(this.active);
  final bool active;
}

final class PipFailed extends NativeEvent {
  PipFailed(this.reason);
  final String reason;
}

final class PipNote extends NativeEvent {
  PipNote(this.line);
  final String line;
}

final class BatteryChanged extends NativeEvent {
  BatteryChanged({required this.level, required this.charging});
  final double? level;
  final bool charging;
}

final class LumaMeasured extends NativeEvent {
  LumaMeasured(
    this.mean, {
    double? seen,
    this.skipTemporal,
    this.frameErrors,
    this.frameMs,
  }) : seen = seen ?? mean;
  final double mean;
  final double seen;
  final bool? skipTemporal;
  final int? frameErrors;
  final int? frameMs;
}

final class MotionMeasured extends NativeEvent {
  MotionMeasured(this.share);
  final double share;
}

final class LoudnessMeasured extends NativeEvent {
  LoudnessMeasured(this.level);
  final double level;
}

final class CryMeasured extends NativeEvent {
  CryMeasured(this.score);
  final double score;
}

final class CryDetectorUnavailable extends NativeEvent {}

final class CameraFramesStopped extends NativeEvent {}

final class MicSamplesStopped extends NativeEvent {}

abstract interface class NunuNative {
  Stream<NativeEvent> get events;

  Future<bool> isPipSupported();
  Future<bool> isPipActive();
  Future<bool> attachPip({
    required String remoteTrackId,
    required bool autoEnter,
  });
  Future<void> setPipAutoEnter(bool enabled);
  Future<void> setPipRim(PipRim rim);
  Future<void> detachPip();

  Future<void> startService({required MonitorRole role, required String title});
  Future<void> stopService();

  Future<void> startAnalysis({
    required String videoTrackId,
    required String audioTrackId,
  });
  Future<void> stopAnalysis();
  Future<void> setNightProcessing(bool enabled);
  Future<bool> setNightExposure(bool enabled);
  Future<bool> isTorchAdjustable();
  Future<bool> setTorchLevel(double level);

  Future<void> play(NunuSound sound);
  Future<void> stopSiren();

  Future<void> setKeepScreenOn(bool enabled);
  Future<void> setScreenBrightness(double? value);
  Future<void> watchBattery(bool enabled);
  Future<void> openAppSettings();
  Future<bool> isLocalNetworkDenied();
}

class MethodChannelNunuNative implements NunuNative {
  MethodChannelNunuNative() {
    _events.receiveBroadcastStream().listen(_onEvent);
  }

  static const MethodChannel _methods = MethodChannel('nunu/native');
  static const EventChannel _events = EventChannel('nunu/native/events');
  final StreamController<NativeEvent> _controller =
      StreamController<NativeEvent>.broadcast();

  @override
  Stream<NativeEvent> get events => _controller.stream;

  @override
  Future<bool> isPipSupported() async {
    return await _methods.invokeMethod<bool>('isPipSupported') ?? false;
  }

  @override
  Future<bool> isPipActive() async {
    return await _methods.invokeMethod<bool>('isPipActive') ?? false;
  }

  @override
  Future<bool> attachPip({
    required String remoteTrackId,
    required bool autoEnter,
  }) async {
    return await _methods.invokeMethod<bool>('attachPip', {
          'remoteTrackId': remoteTrackId,
          'autoEnter': autoEnter,
        }) ??
        false;
  }

  @override
  Future<void> setPipAutoEnter(bool enabled) {
    return _methods.invokeMethod<void>('setPipAutoEnter', {'enabled': enabled});
  }

  @override
  Future<void> setPipRim(PipRim rim) {
    return _methods.invokeMethod<void>('setPipRim', {'rim': rim.name});
  }

  @override
  Future<void> detachPip() {
    return _methods.invokeMethod<void>('detachPip');
  }

  @override
  Future<void> startService({
    required MonitorRole role,
    required String title,
  }) {
    return _methods.invokeMethod<void>('startService', {
      'role': role.name,
      'title': title,
    });
  }

  @override
  Future<void> stopService() {
    return _methods.invokeMethod<void>('stopService');
  }

  @override
  Future<void> startAnalysis({
    required String videoTrackId,
    required String audioTrackId,
  }) {
    return _methods.invokeMethod<void>('startAnalysis', {
      'videoTrackId': videoTrackId,
      'audioTrackId': audioTrackId,
    });
  }

  @override
  Future<void> stopAnalysis() {
    return _methods.invokeMethod<void>('stopAnalysis');
  }

  @override
  Future<void> setNightProcessing(bool enabled) {
    return _methods.invokeMethod<void>('setNightProcessing', {
      'enabled': enabled,
    });
  }

  @override
  Future<bool> setNightExposure(bool enabled) async {
    return await _methods.invokeMethod<bool>('setNightExposure', {
          'enabled': enabled,
        }) ??
        false;
  }

  @override
  Future<bool> isTorchAdjustable() async {
    return await _methods.invokeMethod<bool>('isTorchAdjustable') ?? false;
  }

  @override
  Future<bool> setTorchLevel(double level) async {
    return await _methods.invokeMethod<bool>('setTorchLevel', {'level': level}) ??
        false;
  }

  @override
  Future<void> play(NunuSound sound) {
    return _methods.invokeMethod<void>('play', {'sound': sound.name});
  }

  @override
  Future<void> stopSiren() {
    return _methods.invokeMethod<void>('stopSiren');
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) {
    return _methods.invokeMethod<void>('setKeepScreenOn', {'enabled': enabled});
  }

  @override
  Future<void> setScreenBrightness(double? value) {
    return _methods.invokeMethod<void>('setScreenBrightness', {'value': value});
  }

  @override
  Future<void> watchBattery(bool enabled) {
    return _methods.invokeMethod<void>('watchBattery', {'enabled': enabled});
  }

  @override
  Future<void> openAppSettings() {
    return _methods.invokeMethod<void>('openAppSettings');
  }

  @override
  Future<bool> isLocalNetworkDenied() async {
    return await _methods.invokeMethod<bool>('isLocalNetworkDenied') ?? false;
  }

  void _onEvent(dynamic raw) {
    if (raw is! Map) return;
    final map = Map<Object?, Object?>.from(raw);
    final type = map['type'];
    if (type is! String) return;
    final event = switch (type) {
      'pipChanged' => PipChanged(map['active'] == true),
      'pipFailed' => PipFailed('${map['reason'] ?? ''}'),
      'pipNote' => PipNote('${map['line'] ?? ''}'),
      'battery' => BatteryChanged(
          level: map['level'] is num ? (map['level'] as num).toDouble() : null,
          charging: map['charging'] == true,
        ),
      'luma' => LumaMeasured(
          (map['mean'] as num?)?.toDouble() ?? 0,
          seen: (map['seen'] as num?)?.toDouble(),
          skipTemporal: map['skipTemporal'] is bool
              ? map['skipTemporal'] as bool
              : null,
          frameErrors: map['frameErrors'] is num
              ? (map['frameErrors'] as num).toInt()
              : null,
          frameMs:
              map['frameMs'] is num ? (map['frameMs'] as num).toInt() : null,
        ),
      'motion' => MotionMeasured((map['share'] as num?)?.toDouble() ?? 0),
      'loudness' => LoudnessMeasured((map['level'] as num?)?.toDouble() ?? 0),
      'cry' => CryMeasured((map['score'] as num?)?.toDouble() ?? 0),
      'cryUnavailable' => CryDetectorUnavailable(),
      'cameraStopped' => CameraFramesStopped(),
      'micStopped' => MicSamplesStopped(),
      _ => null,
    };
    if (event != null) _controller.add(event);
  }
}
