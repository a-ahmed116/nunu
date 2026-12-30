import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/command_limiter.dart';
import 'package:nunu/features/session/domain/control_protocol.dart';
import 'package:nunu/features/session/domain/peer_message.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/session/domain/torch_state.dart';

import '../../../fake_clock.dart';

void main() {
  test('valid control messages round-trip and out-of-range values drop', () {
    final protocol = ControlProtocol(CommandLimiter(FakeClock()));
    const message = PeerMessage.settings(
      cry: SensitivityLevel.high,
      move: SensitivityLevel.low,
      autoNight: true,
    );
    final encoded = protocol.write(message);
    expect(encoded, isNotNull);
    expect(protocol.read(encoded!), message);
    expect(protocol.read('{"t":"level","v":1.4}'), isNull);
    expect(
      protocol.read('{"t":"event","id":1,"kind":"nope","at":0,"ms":null}'),
      isNull,
    );
  });

  test('the 21st command in one second is dropped', () {
    final clock = FakeClock();
    final protocol = ControlProtocol(CommandLimiter(clock));
    const command = PeerMessage.torch(on: true);
    for (var i = 0; i < 20; i++) {
      expect(protocol.write(command), isNotNull);
    }
    expect(protocol.write(command), isNull);
    clock.elapse(const Duration(seconds: 1));
    expect(protocol.write(command), isNotNull);
  });

  test('status is not counted as a command', () {
    final protocol = ControlProtocol(CommandLimiter(FakeClock()));
    const status = PeerMessage.status(
      battery: 0.5,
      charging: false,
      camera: true,
      mic: true,
      torch: TorchState.off,
      night: false,
      nightAuto: true,
      crying: false,
    );
    for (var i = 0; i < 25; i++) {
      expect(protocol.write(status), isNotNull);
    }
  });
}
