import 'package:freezed_annotation/freezed_annotation.dart';

import '../../session/domain/night_event.dart';

part 'live_log.freezed.dart';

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
