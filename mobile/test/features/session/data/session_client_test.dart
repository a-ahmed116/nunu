import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/data/session_client.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/session_message.dart';

void main() {
  test('connectAny tries the next IPv4 address after the first fails', () async {
    final server = SessionServer(
      addressCheck: isAllowedRemoteOrLoopback,
      deviceName: 'Test',
    );
    await server.start();
    addTearDown(server.stop);

    final client = SessionClient(
      hostCheck: (host) => host == '127.0.0.1' || host == '192.168.1.20',
    );
    addTearDown(client.close);

    await client.connectAny(
      hosts: const ['192.168.1.20', '127.0.0.1', 'fe80::1'],
      port: server.port,
      timeout: const Duration(milliseconds: 400),
    );
    expect(client.isOpen, isTrue);
    expect(client.connectedHost, '127.0.0.1');

    client.send(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ),
    );
    final welcome = await client.messages.first.timeout(const Duration(seconds: 5));
    expect(welcome, isA<WelcomeMessage>());
  });

  test('public and IPv6 hosts are refused', () async {
    final client = SessionClient();
    expect(
      () => client.connect(host: '8.8.8.8', port: 54321),
      throwsA(isA<StateError>()),
    );
    expect(
      () => client.connect(host: 'fe80::1', port: 54321),
      throwsA(isA<StateError>()),
    );
  });
}
