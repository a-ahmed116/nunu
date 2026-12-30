import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';

import 'event_kind.dart';
import 'sensitivity_level.dart';
import 'torch_state.dart';

part 'peer_message.freezed.dart';
part 'peer_message.g.dart';

const int peerMessageMaxChars = 2048;
const int peerEventMaxMs = 7 * 24 * 60 * 60 * 1000;

@Freezed(unionKey: 't')
sealed class PeerMessage with _$PeerMessage {
  const factory PeerMessage.status({
    required double? battery,
    required bool charging,
    required bool camera,
    required bool mic,
    required TorchState torch,
    required bool night,
    required bool nightAuto,
    required bool crying,
    @Default(false) bool paused,
  }) = StatusMessage;

  const factory PeerMessage.level({required double v}) = LevelMessage;

  const factory PeerMessage.event({
    required int id,
    required EventKind kind,
    required int at,
    required int? ms,
  }) = EventMessage;

  const factory PeerMessage.end() = EndMessage;

  const factory PeerMessage.settings({
    required SensitivityLevel cry,
    required SensitivityLevel move,
    required bool autoNight,
  }) = SettingsMessage;

  const factory PeerMessage.torch({required bool on}) = TorchMessage;

  const factory PeerMessage.night({required bool on}) = NightMessage;

  factory PeerMessage.fromJson(Map<String, dynamic> json) =>
      _$PeerMessageFromJson(json);
}

PeerMessage? parsePeerMessage(String text) {
  if (text.length > peerMessageMaxChars) return null;
  try {
    final decoded = jsonDecode(text);
    if (decoded is! Map) return null;
    final message = PeerMessage.fromJson(Map<String, dynamic>.from(decoded));
    return _inRange(message) ? message : null;
  } catch (_) {
    return null;
  }
}

bool _inRange(PeerMessage message) {
  return switch (message) {
    StatusMessage(:final battery) =>
      battery == null || (battery >= 0 && battery <= 1),
    LevelMessage(:final v) => v >= 0 && v <= 1,
    EventMessage(:final id, :final at, :final ms) =>
      id >= 0 &&
          at >= 0 &&
          at <= peerEventMaxMs &&
          (ms == null || (ms >= 0 && ms <= peerEventMaxMs)),
    EndMessage() => true,
    SettingsMessage() => true,
    TorchMessage() => true,
    NightMessage() => true,
  };
}

extension PeerMessageEncode on PeerMessage {
  String encode() => jsonEncode(toJson());
}
