import 'package:freezed_annotation/freezed_annotation.dart';

part 'nearby_phone.freezed.dart';

@freezed
abstract class NearbyPhone with _$NearbyPhone {
  const factory NearbyPhone({
    required String id,
    required String name,
    required bool busy,
    required List<String> addresses,
    required int port,
  }) = _NearbyPhone;
}
