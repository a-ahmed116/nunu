import 'package:freezed_annotation/freezed_annotation.dart';

import 'event_kind.dart';

part 'night_event.freezed.dart';

@freezed
abstract class NightEvent with _$NightEvent {
  const factory NightEvent({
    required int id,
    required EventKind kind,
    required DateTime at,
    int? lengthMs,
  }) = _NightEvent;
}
