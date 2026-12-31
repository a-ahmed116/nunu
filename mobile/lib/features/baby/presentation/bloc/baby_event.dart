import 'package:freezed_annotation/freezed_annotation.dart';

part 'baby_event.freezed.dart';

@freezed
sealed class BabyEvent with _$BabyEvent {
  const factory BabyEvent.started() = BabyStarted;
  const factory BabyEvent.qrShown() = BabyQrShown;
  const factory BabyEvent.qrHidden() = BabyQrHidden;
  const factory BabyEvent.tapped() = BabyTapped;
  const factory BabyEvent.endPressed() = BabyEndPressed;
  const factory BabyEvent.sessionChanged() = BabySessionChanged;
  const factory BabyEvent.dimDue() = BabyDimDue;
  const factory BabyEvent.shiftDue() = BabyShiftDue;
  const factory BabyEvent.tick() = BabyTick;
  const factory BabyEvent.micSkipped() = BabyMicSkipped;
  const factory BabyEvent.micRetried() = BabyMicRetried;
}
