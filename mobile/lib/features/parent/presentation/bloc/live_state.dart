import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../session/domain/torch_state.dart';
import '../../domain/live_log.dart';
import '../../domain/parent_session_repository.dart';

part 'live_state.freezed.dart';

enum LiveStatus {
  quiet,
  crying,
  reconnecting,
  lost,
  cameraStopped,
  videoPaused,
  noSound,
}

enum LiveOverlay { none, sheet, confirm }

bool liveFault(LiveStatus status) {
  return status == LiveStatus.lost || status == LiveStatus.cameraStopped;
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
    required double? torchLevel,
    required bool nightOn,
    required bool controlsVisible,
    required bool unseenEvents,
    required LiveLog log,
    required LiveOverlay overlay,
    required DateTime? lastPictureTime,
    required bool inWindow,
    required ParentEndReason? ended,
    required bool pictureShown,
  }) = _LiveState;
}
