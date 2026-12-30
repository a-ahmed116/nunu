import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../domain/lan_address.dart';
import '../domain/session_message.dart';

typedef AddressCheck = bool Function(InternetAddress address);

class SessionClientHandle {
  SessionClientHandle(this.socket, this.remote);

  final WebSocket socket;
  final InternetAddress remote;
  DateTime openedAt = DateTime.now();
  DateTime windowStart = DateTime.now();
  int windowCount = 0;
  bool helloReceived = false;
  String? parentId;
  String? sessionId;
}

class SessionServer {
  SessionServer({
    AddressCheck? addressCheck,
    this.deviceName = 'Nunu',
    Random? random,
  })  : addressCheck = addressCheck ?? isAllowedRemote,
        _random = random ?? Random.secure();

  final AddressCheck addressCheck;
  final String deviceName;
  final Random _random;

  HttpServer? _server;
  final List<SessionClientHandle> _clients = [];
  final Map<String, String> _sessions = {};
  final _messages = StreamController<SessionInbound>.broadcast();
  Timer? _helloTimer;

  Stream<SessionInbound> get messages => _messages.stream;
  int get port => _server?.port ?? 0;
  int get clientCount => _clients.length;

  Future<void> start() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    server.listen(_onRequest);
    _helloTimer = Timer.periodic(const Duration(seconds: 1), (_) => _enforceHello());
  }

  Future<void> stop() async {
    _helloTimer?.cancel();
    _helloTimer = null;
    for (final client in List<SessionClientHandle>.from(_clients)) {
      await client.socket.close();
    }
    _clients.clear();
    _sessions.clear();
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> send(SessionClientHandle client, SessionMessage message) async {
    client.socket.add(message.encode());
  }

  Future<void> _onRequest(HttpRequest request) async {
    final remote = request.connectionInfo?.remoteAddress;
    final protocol = request.headers.value('sec-websocket-protocol') ?? '';
    final protocols = protocol.split(',').map((item) => item.trim()).toSet();
    final refuse = request.uri.path != '/v1' ||
        request.headers.value('origin') != null ||
        !protocols.contains('nunu.v1') ||
        remote == null ||
        !addressCheck(remote) ||
        _clients.length >= 8;
    if (refuse) {
      request.response.statusCode = HttpStatus.forbidden;
      await request.response.close();
      return;
    }
    final socket = await WebSocketTransformer.upgrade(
      request,
      protocolSelector: (offered) =>
          offered.contains('nunu.v1') ? 'nunu.v1' : null,
    );
    socket.pingInterval = const Duration(seconds: 5);
    final handle = SessionClientHandle(socket, remote);
    _clients.add(handle);
    socket.listen(
      (dynamic data) => _onData(handle, data),
      onDone: () => _drop(handle),
      onError: (_) => _drop(handle),
      cancelOnError: true,
    );
  }

  void _onData(SessionClientHandle handle, dynamic data) {
    if (data is! String) {
      handle.socket.close();
      return;
    }
    if (utf8.encode(data).length > sessionMessageMaxBytes) {
      handle.socket.close();
      return;
    }
    final now = DateTime.now();
    if (now.difference(handle.windowStart) >= const Duration(minutes: 1)) {
      handle.windowStart = now;
      handle.windowCount = 0;
    }
    handle.windowCount += 1;
    if (handle.windowCount > 30) {
      handle.socket.close();
      return;
    }
    final message = parseSessionMessage(data);
    if (message == null) return;
    if (!handle.helloReceived) {
      if (message is! HelloMessage) {
        handle.socket.close();
        return;
      }
      handle.helloReceived = true;
      handle.parentId = message.parentId;
      _onHello(handle, message);
      return;
    }
    if (message is ByeMessage) {
      final sessionId = handle.sessionId;
      if (sessionId != null) _sessions.remove(sessionId);
      handle.sessionId = null;
      _drop(handle);
      handle.socket.close();
      return;
    }
    _messages.add(SessionInbound(handle, message));
  }

  void _onHello(SessionClientHandle handle, HelloMessage hello) {
    if (hello.v != 1) {
      send(handle, const SessionMessage.declined(reason: 'version'));
      handle.socket.close();
      return;
    }
    if (hello.session != null) {
      final knownParent = _sessions[hello.session!];
      if (knownParent == null || knownParent != hello.parentId) {
        send(handle, const SessionMessage.declined(reason: 'ended'));
        handle.socket.close();
        return;
      }
      handle.sessionId = hello.session;
      send(
        handle,
        SessionMessage.welcome(session: hello.session!, name: deviceName),
      );
      _messages.add(SessionInbound(handle, hello));
      return;
    }
    final activeParents = _clients
        .where((client) => client.sessionId != null && client != handle)
        .length;
    if (activeParents >= 3) {
      send(handle, const SessionMessage.declined(reason: 'full'));
      handle.socket.close();
      return;
    }
    final session = _randomId();
    handle.sessionId = session;
    _sessions[session] = hello.parentId;
    send(handle, SessionMessage.welcome(session: session, name: deviceName));
    _messages.add(SessionInbound(handle, hello));
  }

  void _enforceHello() {
    final now = DateTime.now();
    for (final client in List<SessionClientHandle>.from(_clients)) {
      if (!client.helloReceived &&
          now.difference(client.openedAt) > const Duration(seconds: 5)) {
        client.socket.close();
      }
    }
  }

  void _drop(SessionClientHandle handle) {
    _clients.remove(handle);
  }

  String _randomId() {
    final bytes = Uint8List(16);
    for (var i = 0; i < bytes.length; i++) {
      bytes[i] = _random.nextInt(256);
    }
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}

class SessionInbound {
  SessionInbound(this.client, this.message);

  final SessionClientHandle client;
  final SessionMessage message;
}
