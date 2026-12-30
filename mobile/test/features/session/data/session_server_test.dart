import 'dart:async';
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

  test(
    'a client that drops and returns with the same session and parentId gets welcome with the same session',
    () async {
      final first = await _open(server.port);
      addTearDown(first.socket.close);
      first.socket.add(
        const SessionMessage.hello(
          v: 1,
          parentId: 'parent-1',
          session: null,
        ).encode(),
      );
      final welcome = await first.next();
      expect(welcome, isA<WelcomeMessage>());
      final session = (welcome as WelcomeMessage).session;
      await first.socket.close();
      await _waitUntil(() => server.clientCount == 0);

      final second = await _open(server.port);
      addTearDown(second.socket.close);
      second.socket.add(
        SessionMessage.hello(
          v: 1,
          parentId: 'parent-1',
          session: session,
        ).encode(),
      );
      final resumed = await second.next();
      expect(resumed, isA<WelcomeMessage>());
      expect((resumed as WelcomeMessage).session, session);
    },
  );

  test('the same session with another parentId gets declined ended', () async {
    final first = await _open(server.port);
    addTearDown(first.socket.close);
    first.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    final welcome = await first.next();
    expect(welcome, isA<WelcomeMessage>());
    final session = (welcome as WelcomeMessage).session;

    final other = await _open(server.port);
    addTearDown(other.socket.close);
    other.socket.add(
      SessionMessage.hello(
        v: 1,
        parentId: 'parent-2',
        session: session,
      ).encode(),
    );
    final declined = await other.next();
    expect(declined, isA<DeclinedMessage>());
    expect((declined as DeclinedMessage).reason, 'ended');
  });

  test('fourth parent gets declined full', () async {
    for (var i = 1; i <= 3; i++) {
      final client = await _open(server.port);
      addTearDown(client.socket.close);
      client.socket.add(
        SessionMessage.hello(
          v: 1,
          parentId: 'parent-$i',
          session: null,
        ).encode(),
      );
      expect(await client.next(), isA<WelcomeMessage>());
    }
    final fourth = await _open(server.port);
    addTearDown(fourth.socket.close);
    fourth.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-4',
        session: null,
      ).encode(),
    );
    final declined = await fourth.next();
    expect(declined, isA<DeclinedMessage>());
    expect((declined as DeclinedMessage).reason, 'full');
  });

  test('unknown session gets declined ended', () async {
    final client = await _open(server.port);
    addTearDown(client.socket.close);
    client.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: 'missing-session-id',
      ).encode(),
    );
    final declined = await client.next();
    expect(declined, isA<DeclinedMessage>());
    expect((declined as DeclinedMessage).reason, 'ended');
  });

  test('oversize frame closes the socket', () async {
    final client = await _open(server.port);
    addTearDown(client.socket.close);
    client.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    expect(await client.next(), isA<WelcomeMessage>());
    client.socket.add('x' * (sessionMessageMaxBytes + 1));
    await _waitUntil(
      () => server.clientCount == 0,
      timeout: const Duration(seconds: 5),
    );
  });

  test('resume while the old socket is open replaces it and counts once', () async {
    final first = await _open(server.port);
    addTearDown(first.socket.close);
    first.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    final welcome = await first.next();
    expect(welcome, isA<WelcomeMessage>());
    final session = (welcome as WelcomeMessage).session;

    final second = await _open(server.port);
    addTearDown(second.socket.close);
    second.socket.add(
      SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: session,
      ).encode(),
    );
    final resumed = await second.next();
    expect(resumed, isA<WelcomeMessage>());
    expect((resumed as WelcomeMessage).session, session);
    await _waitUntil(() => server.clientCount == 1);
    expect(server.parentCount, 1);
  });

  test('bye is delivered with the parent id', () async {
    final left = server.left.first;
    final client = await _open(server.port);
    addTearDown(client.socket.close);
    client.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    final welcome = await client.next();
    final session = (welcome as WelcomeMessage).session;
    client.socket.add(const SessionMessage.bye().encode());
    final departure = await left.timeout(const Duration(seconds: 5));
    expect(departure.parentId, 'parent-1');
    expect(departure.sessionId, session);
    expect(departure.bye, isTrue);
  });

  test(
    'a dropped parent keeps its place until a new parent takes the oldest drop',
    () async {
      final sessions = <String>[];
      final clients = <_Client>[];
      for (var i = 1; i <= 3; i++) {
        final client = await _open(server.port);
        addTearDown(client.socket.close);
        clients.add(client);
        client.socket.add(
          SessionMessage.hello(
            v: 1,
            parentId: 'parent-$i',
            session: null,
          ).encode(),
        );
        final welcome = await client.next();
        expect(welcome, isA<WelcomeMessage>());
        sessions.add((welcome as WelcomeMessage).session);
      }
      await clients.first.socket.close();
      await _waitUntil(() => server.clientCount == 2);

      final fourth = await _open(server.port);
      addTearDown(fourth.socket.close);
      fourth.socket.add(
        const SessionMessage.hello(
          v: 1,
          parentId: 'parent-4',
          session: null,
        ).encode(),
      );
      expect(await fourth.next(), isA<WelcomeMessage>());
      expect(server.sessionCount, 3);
      expect(server.parentCount, 3);

      final resume = await _open(server.port);
      addTearDown(resume.socket.close);
      resume.socket.add(
        SessionMessage.hello(
          v: 1,
          parentId: 'parent-1',
          session: sessions.first,
        ).encode(),
      );
      final declined = await resume.next();
      expect(declined, isA<DeclinedMessage>());
      expect((declined as DeclinedMessage).reason, 'ended');
      expect(server.parentCount, 3);
    },
  );

  test('a second hello on the same socket is ignored', () async {
    final inbound = <SessionMessage>[];
    final sub = server.messages.listen((item) => inbound.add(item.message));
    addTearDown(sub.cancel);
    final client = await _open(server.port);
    addTearDown(client.socket.close);
    client.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    expect(await client.next(), isA<WelcomeMessage>());
    client.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(inbound.whereType<HelloMessage>().length, 1);
    expect(server.parentCount, 1);
  });

  test('the same parent joining again closes the old socket', () async {
    final sockets = <WebSocket>[];
    for (var i = 0; i < 12; i++) {
      final client = await _open(server.port);
      addTearDown(client.socket.close);
      sockets.add(client.socket);
      client.socket.add(
        const SessionMessage.hello(
          v: 1,
          parentId: 'parent-1',
          session: null,
        ).encode(),
      );
      expect(await client.next(), isA<WelcomeMessage>());
      expect(server.clientCount, 1);
    }
    await _waitUntil(
      () => sockets.take(11).every((socket) => socket.readyState != WebSocket.open),
      timeout: const Duration(seconds: 6),
    );
    expect(sockets.last.readyState, WebSocket.open);
    expect(server.clientCount, 1);
  });

  test('after bye the session gets declined ended', () async {
    final first = await _open(server.port);
    addTearDown(first.socket.close);
    first.socket.add(
      const SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: null,
      ).encode(),
    );
    final welcome = await first.next();
    expect(welcome, isA<WelcomeMessage>());
    final session = (welcome as WelcomeMessage).session;
    first.socket.add(const SessionMessage.bye().encode());
    await _waitUntil(() => server.clientCount == 0);

    final second = await _open(server.port);
    addTearDown(second.socket.close);
    second.socket.add(
      SessionMessage.hello(
        v: 1,
        parentId: 'parent-1',
        session: session,
      ).encode(),
    );
    final declined = await second.next();
    expect(declined, isA<DeclinedMessage>());
    expect((declined as DeclinedMessage).reason, 'ended');
  });
}

class _Client {
  _Client(this.socket) {
    socket.listen((dynamic raw) {
      if (raw is! String) return;
      final message = parseSessionMessage(raw);
      if (message == null) return;
      _queue.add(message);
      _wake?.complete();
      _wake = null;
    });
  }

  final WebSocket socket;
  final _queue = <SessionMessage>[];
  Completer<void>? _wake;

  Future<SessionMessage> next() async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (_queue.isEmpty) {
      final left = deadline.difference(DateTime.now());
      if (left <= Duration.zero) fail('timeout');
      final wake = _wake = Completer<void>();
      await wake.future.timeout(left);
    }
    return _queue.removeAt(0);
  }
}

Future<_Client> _open(int port) async {
  final socket = await WebSocket.connect(
    'ws://127.0.0.1:$port/v1',
    protocols: const ['nunu.v1'],
  );
  return _Client(socket);
}

Future<void> _waitUntil(
  bool Function() ready, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('timeout');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
