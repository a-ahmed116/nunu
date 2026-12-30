import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nunu/features/session/data/session_server.dart';
import 'package:nunu/features/session/domain/lan_address.dart';
import 'package:nunu/features/session/domain/session_message.dart';

void main() {
  late SessionServer server;

  setUp(() async {
    server = SessionServer(
      addressCheck: isAllowedRemoteOrLoopback,
      deviceName: 'Test',
    );
    await server.start();
  });

  tearDown(() async {
    await server.stop();
  });

  test('a proper client gets welcome', () async {
    final socket = await WebSocket.connect(
      'ws://127.0.0.1:${server.port}/v1',
      protocols: const ['nunu.v1'],
    );
    addTearDown(socket.close);
    socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    final raw = await socket.first.timeout(const Duration(seconds: 5));
    expect(raw, isA<String>());
    final message = parseSessionMessage(raw as String);
    expect(message, isA<WelcomeMessage>());
    final welcome = message! as WelcomeMessage;
    expect(welcome.name, 'Test');
    expect(welcome.session, isNotEmpty);
  });

  test('a request with an Origin header is refused', () async {
    expect(
      () => WebSocket.connect(
        'ws://127.0.0.1:${server.port}/v1',
        protocols: const ['nunu.v1'],
        headers: const {'Origin': 'http://example.invalid'},
      ),
      throwsA(anything),
    );
  });

  test('a missing subprotocol is refused', () async {
    expect(
      () => WebSocket.connect('ws://127.0.0.1:${server.port}/v1'),
      throwsA(anything),
    );
  });

  test('a wrong path is refused', () async {
    expect(
      () => WebSocket.connect(
        'ws://127.0.0.1:${server.port}/v0',
        protocols: const ['nunu.v1'],
      ),
      throwsA(anything),
    );
  });
}
