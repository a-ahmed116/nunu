import 'command_limiter.dart';
import 'peer_message.dart';

enum ControlSide { baby, parent }

class ControlProtocol {
  ControlProtocol(this.limiter, {required this.side});

  final CommandLimiter limiter;
  final ControlSide side;

  PeerMessage? read(String text) {
    final message = parsePeerMessage(text);
    if (message == null) return null;
    if (!_allowedIncoming(message)) return null;
    if (side == ControlSide.baby && _isCommand(message) && !limiter.allow()) {
      return null;
    }
    return message;
  }

  String? write(PeerMessage message) {
    if (!_allowedOutgoing(message)) return null;
    if (side == ControlSide.parent && _isCommand(message) && !limiter.allow()) {
      return null;
    }
    final encoded = message.encode();
    if (encoded.length > peerMessageMaxChars) return null;
    return encoded;
  }

  bool _isCommand(PeerMessage message) {
    return message is SettingsMessage ||
        message is TorchMessage ||
        message is NightMessage;
  }

  bool _allowedIncoming(PeerMessage message) {
    return switch (side) {
      ControlSide.parent => message is StatusMessage ||
          message is LevelMessage ||
          message is EventMessage ||
          message is EndMessage,
      ControlSide.baby => _isCommand(message),
    };
  }

  bool _allowedOutgoing(PeerMessage message) {
    return switch (side) {
      ControlSide.baby => message is StatusMessage ||
          message is LevelMessage ||
          message is EventMessage ||
          message is EndMessage,
      ControlSide.parent => _isCommand(message),
    };
  }
}
