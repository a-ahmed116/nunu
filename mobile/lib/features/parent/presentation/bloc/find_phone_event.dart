import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../session/domain/discovery_fault.dart';
import '../../../session/domain/join_target.dart';
import '../../../session/domain/nearby_phone.dart';

part 'find_phone_event.freezed.dart';

@freezed
sealed class FindPhoneEvent with _$FindPhoneEvent {
  const factory FindPhoneEvent.started() = FindPhoneStarted;
  const factory FindPhoneEvent.connectPressed({required NearbyPhone phone}) =
      FindPhoneConnectPressed;
  const factory FindPhoneEvent.retryPressed() = FindPhoneRetryPressed;
  const factory FindPhoneEvent.scanJoined({required JoinTarget target}) =
      FindPhoneScanJoined;
  const factory FindPhoneEvent.phonesSeen({required List<NearbyPhone> phones}) =
      FindPhonePhonesSeen;
  const factory FindPhoneEvent.faultSeen({DiscoveryFault? fault}) =
      FindPhoneFaultSeen;
  const factory FindPhoneEvent.sessionChanged() = FindPhoneSessionChanged;
}
