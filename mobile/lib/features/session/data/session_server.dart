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
  bool left = false;
}

class SessionLeft {
  SessionLeft({
    required this.parentId,
    required this.sessionId,
    required this.bye,
  });

  final String? parentId;
  final String? sessionId;
  final bool bye;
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
  final _left = StreamController<SessionLeft>.broadcast();
  Timer? _helloTimer;
  int _pending = 0;

  Stream<SessionInbound> get messages => _messages.stream;
  Stream<SessionLeft> get left => _left.stream;
  int get port => _server?.port ?? 0;
  int get clientCount => _clients.length;
  int get parentCount {
    final ids = <String>{};
    for (final client in _clients) {
      final parentId = client.parentId;
      if (client.sessionId != null && parentId != null) ids.add(parentId);
    }
    return ids.length;
  }

  Future<void> start() async {
    if (_server != null) return;
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    _server = server;
    server.listen(_onRequest, onError: (_) {});
    _helloTimer = Timer.periodic(const Duration(seconds: 1), (_) => _enforceHello());
  }

  Future<void> stop() async {
    _helloTimer?.cancel();
    _helloTimer = null;
    for (final client in List<SessionClientHandle>.from(_clients)) {
      try {
        await client.socket.close();
      } catch (_) {}
    }
    _clients.clear();
    _sessions.clear();
    _pending = 0;
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> send(SessionClientHandle client, SessionMessage message) async {
    try {
      client.socket.add(message.encode());
    } catch (_) {}
  }

  Future<void> _onRequest(HttpRequest request) async {
    try {
      await _handleRequest(request);
    } catch (_) {
      await _closeRequest(request);
    }
  }

  Future<void> _handleRequest(HttpRequest request) async {
    final remote = request.connectionInfo?.remoteAddress;
    final protocols = _headerValues(request, 'sec-websocket-protocol')
        .expand((item) => item.split(','))
        .map((item) => item.trim())
        .toSet();
    final refuse = request.uri.path != '/v1' ||
        _headerValues(request, 'origin').isNotEmpty ||
        !protocols.contains('nunu.v1') ||
        remote == null ||
        !addressCheck(remote) ||
        _clients.length + _pending >= 8;
    if (refuse) {
      request.response.statusCode = HttpStatus.forbidden;
      await _closeRequest(request);
      return;
    }
    _pending += 1;
    WebSocket socket;
    try {
      socket = await WebSocketTransformer.upgrade(
        request,
        protocolSelector: (offered) =>
            offered.contains('nunu.v1') ? 'nunu.v1' : null,
      );
    } catch (_) {
      await _closeRequest(request);
      return;
    } finally {
      if (_pending > 0) _pending -= 1;
    }
    socket.pingInterval = const Duration(seconds: 5);
    final handle = SessionClientHandle(socket, remote);
    _clients.add(handle);
    socket.listen(
      (dynamic data) => _onData(handle, data),
      onDone: () => _drop(handle, bye: false),
      onError: (_) => _drop(handle, bye: false),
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
      _messages.add(SessionInbound(handle, message));
      _drop(handle, bye: true);
      handle.sessionId = null;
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
      _replaceParent(handle, hello.parentId, hello.session);
      handle.sessionId = hello.session;
      send(
        handle,
        SessionMessage.welcome(session: hello.session!, name: deviceName),
      );
      _messages.add(SessionInbound(handle, hello));
      return;
    }
    _replaceParent(handle, hello.parentId, null);
    if (parentCount >= 3) {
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

  void _replaceParent(
    SessionClientHandle handle,
    String parentId,
    String? sessionId,
  ) {
    for (final other in List<SessionClientHandle>.from(_clients)) {
      if (identical(other, handle)) continue;
      final sameParent = other.parentId == parentId;
      final sameSession = sessionId != null && other.sessionId == sessionId;
      if (!sameParent && !sameSession) continue;
      _drop(other, bye: false);
      other.sessionId = null;
      other.socket.close();
    }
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

  void _drop(SessionClientHandle handle, {required bool bye}) {
    _clients.remove(handle);
    if (handle.left) return;
    if (!handle.helloReceived && !bye) return;
    handle.left = true;
    if (!_left.isClosed) {
      _left.add(
        SessionLeft(
          parentId: handle.parentId,
          sessionId: handle.sessionId,
          bye: bye,
        ),
      );
    }
  }

  List<String> _headerValues(HttpRequest request, String name) {
    try {
      return request.headers[name] ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _closeRequest(HttpRequest request) async {
    try {
      await request.response.close();
    } catch (_) {}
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
