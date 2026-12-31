import 'package:freezed_annotation/freezed_annotation.dart';

part 'live_event.freezed.dart';

@freezed
sealed class LiveEvent with _$LiveEvent {
  const factory LiveEvent.started() = LiveStarted;
  const factory LiveEvent.pictureTapped() = LivePictureTapped;
  const factory LiveEvent.soundToggled() = LiveSoundToggled;
  const factory LiveEvent.flashToggled() = LiveFlashToggled;
  const factory LiveEvent.flashLevel(double level) = LiveFlashLevel;
  const factory LiveEvent.nightToggled() = LiveNightToggled;
  const factory LiveEvent.sheetOpened() = LiveSheetOpened;
  const factory LiveEvent.endPressed() = LiveEndPressed;
  const factory LiveEvent.endConfirmed() = LiveEndConfirmed;
  const factory LiveEvent.keepWatching() = LiveKeepWatching;
  const factory LiveEvent.alarmStopped() = LiveAlarmStopped;
  const factory LiveEvent.sessionChanged() = LiveSessionChanged;
  const factory LiveEvent.firstFrame() = LiveFirstFrame;
}
