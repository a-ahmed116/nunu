import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/discovery_fault.dart';
import 'package:nunu/features/session/domain/discovery_id.dart';
import 'package:nunu/features/session/domain/join_payload.dart';
import 'package:nunu/features/session/domain/nearby_phone.dart';
import 'package:nunu/features/session/domain/txt_record.dart';

void main() {
  const validId = 'abcdefghijklmnopqrstuv';

  test('valid TXT is accepted', () {
    final phone = parseDiscoveryTxt(
      attributes: const {
        'v': '1',
        'id': validId,
        'n': ' Pixel ',
        's': 'ready',
      },
      port: 54321,
      hostAddresses: const ['192.168.1.20', 'fe80::1'],
    );
    expect(
      phone,
      const NearbyPhone(
        id: validId,
        name: 'Pixel',
        busy: false,
        addresses: ['192.168.1.20'],
        port: 54321,
      ),
    );
  });

  test('bad version, id and port are ignored', () {
    expect(
      parseDiscoveryTxt(
        attributes: const {'v': '2', 'id': validId, 'n': 'A', 's': 'ready'},
        port: 54321,
        hostAddresses: const ['192.168.1.20'],
      ),
      isNull,
    );
    expect(
      parseDiscoveryTxt(
        attributes: const {'v': '1', 'id': 'short', 'n': 'A', 's': 'ready'},
        port: 54321,
        hostAddresses: const ['192.168.1.20'],
      ),
      isNull,
    );
    expect(
      parseDiscoveryTxt(
        attributes: const {'v': '1', 'id': validId, 'n': 'A', 's': 'ready'},
        port: 80,
        hostAddresses: const ['192.168.1.20'],
      ),
      isNull,
    );
  });

  test('valid QR is accepted', () {
    final raw = buildJoinPayload(
      id: validId,
      addresses: const ['192.168.1.20'],
      port: 54321,
      name: 'Pixel',
    );
    final target = parseJoinPayload(raw);
    expect(target, isNotNull);
    expect(target!.id, validId);
    expect(target.addresses, ['192.168.1.20']);
    expect(target.port, 54321);
    expect(target.name, 'Pixel');
  });

  test('public address, wrong scheme and oversize QR are refused', () {
    expect(
      parseJoinPayload(
        'nunu://join?v=1&id=$validId&a=8.8.8.8&p=54321&n=Pixel',
      ),
      isNull,
    );
    expect(
      parseJoinPayload(
        'https://join?v=1&id=$validId&a=192.168.1.20&p=54321&n=Pixel',
      ),
      isNull,
    );
    expect(parseJoinPayload('nunu://join?${'x' * 200}'), isNull);
  });

  test('policy denial is recognised', () {
    expect(isPolicyDenial(Exception('kDNSServiceErr_PolicyDenied')), isTrue);
    expect(isPolicyDenial(Exception('error -65570')), isTrue);
    expect(isPolicyDenial(Exception('local network policy')), isFalse);
    expect(isPolicyDenial(Exception('timeout')), isFalse);
  });

  test('a long Arabic name with four addresses still parses', () {
    const addresses = [
      '192.168.1.20',
      '192.168.1.21',
      '10.0.0.2',
      '172.16.0.3',
    ];
    final raw = buildJoinPayload(
      id: validId,
      addresses: addresses,
      port: 54321,
      name: 'ن' * 40,
    );
    expect(raw.length < joinPayloadMaxChars, isTrue);
    final target = parseJoinPayload(raw);
    expect(target, isNotNull);
    expect(target!.id, validId);
    expect(target.addresses, addresses);
    expect(target.port, 54321);
  });

  test('trimDiscoveryName cuts by runes', () {
    final emoji = '😀' * 41;
    final trimmed = trimDiscoveryName(emoji);
    expect(trimmed.runes.length, 40);
    expect(trimmed, '😀' * 40);
  });
}
