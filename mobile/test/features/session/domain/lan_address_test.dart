import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/domain/lan_address.dart';

void main() {
  test('private IPv4 is allowed', () {
    expect(isAllowedConnectHost('192.168.1.20'), isTrue);
  });

  test('public IPv4 is refused', () {
    expect(isAllowedConnectHost('8.8.8.8'), isFalse);
  });

  test('hostname is refused', () {
    expect(isAllowedConnectHost('example.com'), isFalse);
  });

  test('fe80::1 is refused', () {
    expect(isAllowedConnectHost('fe80::1'), isFalse);
  });

  test('filterLanAddresses keeps only private IPv4', () {
    expect(
      filterLanAddresses(['fe80::1', '192.168.1.20']),
      ['192.168.1.20'],
    );
  });
}
