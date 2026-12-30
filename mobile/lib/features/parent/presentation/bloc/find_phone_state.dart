import 'package:freezed_annotation/freezed_annotation.dart';

import '../../../session/domain/nearby_phone.dart';

part 'find_phone_state.freezed.dart';

@freezed
sealed class FindPhoneState with _$FindPhoneState {
  const factory FindPhoneState.searching() = FindPhoneSearching;
  const factory FindPhoneState.nearby({required List<NearbyPhone> phones}) =
      FindPhoneNearby;
  const factory FindPhoneState.connecting({required NearbyPhone phone}) =
      FindPhoneConnecting;
  const factory FindPhoneState.unreachable({required NearbyPhone phone}) =
      FindPhoneUnreachable;
  const factory FindPhoneState.networkBlocked() = FindPhoneNetworkBlocked;
}
