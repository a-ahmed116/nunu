import 'dart:convert';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'session_message.freezed.dart';
part 'session_message.g.dart';

const int sessionMessageMaxBytes = 64 * 1024;

@Freezed(unionKey: 't')
sealed class SessionMessage with _$SessionMessage {
  const factory SessionMessage.hello({
    required int v,
    required String parentId,
    required String? session,
  }) = HelloMessage;

  const factory SessionMessage.welcome({
    required String session,
    required String name,
  }) = WelcomeMessage;

  const factory SessionMessage.declined({required String reason}) =
      DeclinedMessage;

  const factory SessionMessage.offer({
    required String sdp,
    required bool restart,
  }) = OfferMessage;

  const factory SessionMessage.answer({required String sdp}) = AnswerMessage;

  const factory SessionMessage.bye() = ByeMessage;

  factory SessionMessage.fromJson(Map<String, dynamic> json) =>
      _$SessionMessageFromJson(json);
}

SessionMessage? parseSessionMessage(String text) {
  if (text.length > sessionMessageMaxBytes) return null;
  try {
    final decoded = jsonDecode(text);
    if (decoded is! Map) return null;
    final message = SessionMessage.fromJson(Map<String, dynamic>.from(decoded));
    return _sessionInRange(message) ? message : null;
  } catch (_) {
    return null;
  }
}

bool _sessionInRange(SessionMessage message) {
  return switch (message) {
    HelloMessage(:final parentId, :final session) =>
      parentId.isNotEmpty &&
          parentId.length <= 64 &&
          (session == null || (session.isNotEmpty && session.length <= 64)),
    WelcomeMessage(:final session) =>
      session.isNotEmpty && session.length <= 64,
    DeclinedMessage(:final reason) =>
      reason == 'full' ||
          reason == 'version' ||
          reason == 'ended' ||
          reason == 'media',
    OfferMessage(:final sdp) => sdp.isNotEmpty && sdp.length <= 60000,
    AnswerMessage(:final sdp) => sdp.isNotEmpty && sdp.length <= 60000,
    ByeMessage() => true,
  };
}

extension SessionMessageEncode on SessionMessage {
  String encode() => jsonEncode(toJson());
}
