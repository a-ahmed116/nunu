import 'package:freezed_annotation/freezed_annotation.dart';

part 'join_target.freezed.dart';

@freezed
abstract class JoinTarget with _$JoinTarget {
  const factory JoinTarget({
    required String id,
    required String name,
    required List<String> addresses,
    required int port,
  }) = _JoinTarget;
}
