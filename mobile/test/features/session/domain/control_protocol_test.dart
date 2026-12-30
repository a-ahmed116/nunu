import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/command_limiter.dart';
import 'package:nunu/features/session/domain/control_protocol.dart';
import 'package:nunu/features/session/domain/peer_message.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/session/domain/torch_state.dart';

import '../../../fake_clock.dart';

ControlProtocol _parent([FakeClock? clock]) => ControlProtocol(
      CommandLimiter(clock ?? FakeClock()),
      side: ControlSide.parent,
    );

ControlProtocol _baby([FakeClock? clock]) => ControlProtocol(
      CommandLimiter(clock ?? FakeClock()),
      side: ControlSide.baby,
    );

void main() {
  test('valid control messages round-trip and out-of-range values drop', () {
    final parent = _parent();
    final baby = _baby();
    const message = PeerMessage.settings(
      cry: SensitivityLevel.high,
      move: SensitivityLevel.low,
      autoNight: true,
    );
    final encoded = parent.write(message);
    expect(encoded, isNotNull);
    expect(baby.read(encoded!), message);
    expect(baby.write(const PeerMessage.level(v: 0.4)), isNotNull);
    expect(parent.read('{"t":"level","v":0.4}'), const PeerMessage.level(v: 0.4));
    expect(parent.read('{"t":"level","v":1.4}'), isNull);
    expect(
      parent.read('{"t":"event","id":1,"kind":"nope","at":0,"ms":null}'),
      isNull,
    );
  });

  test('the 21st command in one second is dropped', () {
    final clock = FakeClock();
    final protocol = _parent(clock);
    const command = PeerMessage.torch(on: true);
    for (var i = 0; i < 20; i++) {
      expect(protocol.write(command), isNotNull);
    }
    expect(protocol.write(command), isNull);
    clock.elapse(const Duration(seconds: 1));
    expect(protocol.write(command), isNotNull);
  });

  test('status is not counted as a command', () {
    final protocol = _baby();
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

  test('baby receive drops the 21st command and parent drops baby-only sends',
      () {
    final baby = _baby();
    const torch = '{"t":"torch","on":true}';
    for (var i = 0; i < 20; i++) {
      expect(baby.read(torch), const PeerMessage.torch(on: true));
    }
    expect(baby.read(torch), isNull);
    expect(_parent().read(torch), isNull);
    expect(
      _baby().read(
        '{"t":"status","battery":0.5,"charging":false,"camera":true,"mic":true,"torch":"off","night":false,"nightAuto":true,"crying":false}',
      ),
      isNull,
    );
    expect(_parent().write(const PeerMessage.torch(on: true)), isNotNull);
    expect(_baby().write(const PeerMessage.torch(on: true)), isNull);
  });

  test('event times above 7 days and negative ids are dropped', () {
    final parent = _parent();
    expect(
      parent.read('{"t":"event","id":0,"kind":"cry","at":0,"ms":null}'),
      isNotNull,
    );
    expect(
      parent.read(
        '{"t":"event","id":1,"kind":"cry","at":604800000,"ms":604800000}',
      ),
      isNotNull,
    );
    expect(
      parent.read('{"t":"event","id":1,"kind":"cry","at":604800001,"ms":null}'),
      isNull,
    );
    expect(
      parent.read('{"t":"event","id":1,"kind":"cry","at":0,"ms":604800001}'),
      isNull,
    );
    expect(
      parent.read('{"t":"event","id":-1,"kind":"cry","at":0,"ms":null}'),
      isNull,
    );
  });
}
