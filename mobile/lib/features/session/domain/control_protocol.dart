import 'command_limiter.dart';
import 'peer_message.dart';

class ControlProtocol {
  ControlProtocol(this.limiter);

  final CommandLimiter limiter;

  PeerMessage? read(String text) => parsePeerMessage(text);

  String? write(PeerMessage message) {
    if (_isCommand(message) && !limiter.allow()) return null;
    final encoded = message.encode();
    if (encoded.length > peerMessageMaxChars) return null;
    return encoded;
  }

  bool _isCommand(PeerMessage message) {
    return message is SettingsMessage ||
        message is TorchMessage ||
        message is NightMessage;
  }
}
