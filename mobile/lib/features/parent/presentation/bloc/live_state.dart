import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../session/domain/night_event.dart';
import '../../../session/domain/torch_state.dart';
import '../../domain/parent_session_repository.dart';

part 'live_state.freezed.dart';

enum LiveStatus {
  quiet,
  crying,
  reconnecting,
  lost,
  cameraStopped,
  microphoneStopped,
}

enum LiveOverlay { none, sheet, confirm }

@freezed
abstract class NightMinute with _$NightMinute {
  const factory NightMinute({
    required DateTime minute,
    required double peak,
  }) = _NightMinute;
}

@freezed
abstract class LiveLog with _$LiveLog {
  const factory LiveLog({
    required List<NightMinute> minutes,
    required List<NightEvent> events,
  }) = _LiveLog;
}

@freezed
abstract class LiveState with _$LiveState {
  const factory LiveState({
    required LiveStatus status,
    required Duration timer,
    required double? battery,
    required bool batteryLow,
    required bool soundOn,
    required TorchState torch,
    required bool nightOn,
    required bool controlsVisible,
    required bool unseenEvents,
    required LiveLog log,
    required LiveOverlay overlay,
    required bool alarmOn,
    required DateTime? lastPictureTime,
    required bool inWindow,
    required ParentEndReason? ended,
  }) = _LiveState;
}
