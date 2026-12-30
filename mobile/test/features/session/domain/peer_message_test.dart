import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/event_kind.dart';
import 'package:nunu/features/session/domain/peer_message.dart';
import 'package:nunu/features/session/domain/sensitivity_level.dart';
import 'package:nunu/features/session/domain/torch_state.dart';

void main() {
  test('status round-trips', () {
    const message = PeerMessage.status(
      battery: 0.78,
      charging: false,
      camera: true,
      mic: true,
      torch: TorchState.off,
      night: false,
      nightAuto: true,
      crying: false,
    );
    final parsed = parsePeerMessage(message.encode());
    expect(parsed, message);
  });

  test('status without paused reads as false', () {
    final parsed = parsePeerMessage(
      '{"t":"status","battery":0.5,"charging":false,"camera":true,"mic":true,"torch":"off","night":false,"nightAuto":true,"crying":false}',
    );
    expect(parsed, isA<StatusMessage>());
    expect((parsed! as StatusMessage).paused, isFalse);
  });

  test('torch level outside 0.05 to 1 is rejected', () {
    expect(parsePeerMessage('{"t":"torch","on":true,"level":0.01}'), isNull);
    expect(parsePeerMessage('{"t":"torch","on":true,"level":1.2}'), isNull);
    final parsed = parsePeerMessage('{"t":"torch","on":true}');
    expect((parsed! as TorchMessage).level, 1);
    expect(
      parsePeerMessage(
        '{"t":"status","battery":0.5,"charging":false,"camera":true,"mic":true,"torch":"on","night":false,"nightAuto":true,"crying":false,"torchLevel":0.01}',
      ),
      isNull,
    );
  });

  test('level round-trips', () {
    const message = PeerMessage.level(v: 0.4);
    expect(parsePeerMessage(message.encode()), message);
  });

  test('event round-trips', () {
    const message = PeerMessage.event(
      id: 7,
      kind: EventKind.cry,
      at: 1200,
      ms: null,
    );
    expect(parsePeerMessage(message.encode()), message);
  });

  test('end round-trips', () {
    const message = PeerMessage.end();
    expect(parsePeerMessage(message.encode()), message);
  });

  test('settings round-trips', () {
    const message = PeerMessage.settings(
      cry: SensitivityLevel.medium,
      move: SensitivityLevel.low,
      autoNight: true,
    );
    expect(parsePeerMessage(message.encode()), message);
  });

  test('torch round-trips', () {
    const message = PeerMessage.torch(on: true);
    expect(parsePeerMessage(message.encode()), message);
  });

  test('night round-trips', () {
    const message = PeerMessage.night(on: false);
    expect(parsePeerMessage(message.encode()), message);
  });

  test('oversize is dropped', () {
    final text = '{"t":"end","pad":"${'x' * 2100}"}';
    expect(text.length > peerMessageMaxChars, isTrue);
    expect(parsePeerMessage(text), isNull);
  });

  test('unknown kind is dropped', () {
    expect(parsePeerMessage('{"t":"nope"}'), isNull);
  });

  test('out-of-range values are dropped', () {
    expect(
      parsePeerMessage(
        '{"t":"status","battery":1.4,"charging":false,"camera":true,"mic":true,"torch":"off","night":false,"nightAuto":true,"crying":false}',
      ),
      isNull,
    );
    expect(parsePeerMessage('{"t":"level","v":-0.1}'), isNull);
    expect(
      parsePeerMessage('{"t":"event","id":1,"kind":"cry","at":-1,"ms":null}'),
      isNull,
    );
  });
}
