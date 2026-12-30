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

class _HeldSession {
  _HeldSession(this.parentId);

  final String parentId;
  DateTime? droppedAt;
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
  final Map<String, _HeldSession> _sessions = {};
  final _messages = StreamController<SessionInbound>.broadcast();
  final _left = StreamController<SessionLeft>.broadcast();
  final _forgotten = StreamController<String>.broadcast();
  Timer? _helloTimer;
  int _pending = 0;
  int _generation = 0;
  bool _stopped = true;

  Stream<SessionInbound> get messages => _messages.stream;
  Stream<SessionLeft> get left => _left.stream;
  Stream<String> get forgotten => _forgotten.stream;
  int get port => _server?.port ?? 0;
  int get clientCount => _clients.length;
  int get sessionCount => _sessions.length;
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
    _stopped = false;
    final generation = ++_generation;
    final server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    if (_stopped || generation != _generation) {
      await server.close(force: true);
      return;
    }
    _server = server;
    server.listen(_onRequest, onError: (_) {});
    _helloTimer = Timer.periodic(const Duration(seconds: 1), (_) => _enforceHello());
  }

  Future<void> stop() async {
    _stopped = true;
    _generation += 1;
    _helloTimer?.cancel();
    _helloTimer = null;
    for (final client in List<SessionClientHandle>.from(_clients)) {
      client.left = true;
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
    final generation = _generation;
    final remote = request.connectionInfo?.remoteAddress;
    final protocols = _headerValues(request, 'sec-websocket-protocol')
        .expand((item) => item.split(','))
        .map((item) => item.trim())
        .toSet();
    final refuse = _stopped ||
        request.uri.path != '/v1' ||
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
    if (_stopped || generation != _generation) {
      try {
        await socket.close();
      } catch (_) {}
      return;
    }
    socket.pingInterval = const Duration(seconds: 5);
    final handle = SessionClientHandle(socket, remote);
    _clients.add(handle);
    socket.listen(
      (dynamic data) => _onData(handle, data),
      onDone: () => _onSocketGone(handle),
      onError: (_) => _onSocketGone(handle),
      cancelOnError: true,
    );
  }

  void _onData(SessionClientHandle handle, dynamic data) {
    if (_stopped) return;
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
    if (message is HelloMessage) return;
    if (message is ByeMessage) {
      final sessionId = handle.sessionId;
      if (sessionId != null) _forget(sessionId);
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
      final held = _sessions[hello.session!];
      if (held == null || held.parentId != hello.parentId) {
        send(handle, const SessionMessage.declined(reason: 'ended'));
        handle.socket.close();
        return;
      }
      if (_connectedCountExcept(handle) >= 3 &&
          !_isConnectedSession(hello.session!)) {
        send(handle, const SessionMessage.declined(reason: 'full'));
        handle.socket.close();
        return;
      }
      _replaceParent(handle, hello.parentId, hello.session);
      handle.sessionId = hello.session;
      held.droppedAt = null;
      send(
        handle,
        SessionMessage.welcome(session: hello.session!, name: deviceName),
      );
      _messages.add(SessionInbound(handle, hello));
      return;
    }
    _forgetParent(hello.parentId);
    _replaceParent(handle, hello.parentId, null);
    if (!_takePlace()) {
      send(handle, const SessionMessage.declined(reason: 'full'));
      handle.socket.close();
      return;
    }
    final session = _randomId();
    handle.sessionId = session;
    _sessions[session] = _HeldSession(hello.parentId);
    send(handle, SessionMessage.welcome(session: session, name: deviceName));
    _messages.add(SessionInbound(handle, hello));
  }

  bool _takePlace() {
    if (_sessions.length < 3) return true;
    if (_connectedSessionCount() >= 3) return false;
    String? oldestId;
    DateTime? oldestAt;
    for (final entry in _sessions.entries) {
      if (_isConnectedSession(entry.key)) continue;
      final droppedAt = entry.value.droppedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      if (oldestAt == null || droppedAt.isBefore(oldestAt)) {
        oldestAt = droppedAt;
        oldestId = entry.key;
      }
    }
    if (oldestId == null) return false;
    _forget(oldestId);
    return true;
  }

  void _forgetParent(String parentId) {
    final ids = _sessions.entries
        .where((entry) => entry.value.parentId == parentId)
        .map((entry) => entry.key)
        .toList();
    for (final id in ids) {
      _forget(id);
    }
  }

  void _forget(String sessionId) {
    if (_sessions.remove(sessionId) == null) return;
    if (!_forgotten.isClosed) _forgotten.add(sessionId);
  }

  bool _isConnectedSession(String sessionId) {
    return _clients.any((client) => client.sessionId == sessionId);
  }

  int _connectedSessionCount() {
    final ids = <String>{};
    for (final client in _clients) {
      final sessionId = client.sessionId;
      if (sessionId != null) ids.add(sessionId);
    }
    return ids.length;
  }

  int _connectedCountExcept(SessionClientHandle handle) {
    final ids = <String>{};
    for (final client in _clients) {
      if (identical(client, handle)) continue;
      final parentId = client.parentId;
      if (client.sessionId != null && parentId != null) ids.add(parentId);
    }
    return ids.length;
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

  void _onSocketGone(SessionClientHandle handle) {
    final sessionId = handle.sessionId;
    _drop(handle, bye: false);
    if (sessionId != null && !_isConnectedSession(sessionId)) {
      final held = _sessions[sessionId];
      held?.droppedAt ??= DateTime.now();
    }
  }

  void _drop(SessionClientHandle handle, {required bool bye}) {
    _clients.remove(handle);
    if (handle.left) return;
    if (!handle.helloReceived && !bye) return;
    handle.left = true;
    if (_stopped || _left.isClosed) return;
    _left.add(
      SessionLeft(
        parentId: handle.parentId,
        sessionId: handle.sessionId,
        bye: bye,
      ),
    );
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
