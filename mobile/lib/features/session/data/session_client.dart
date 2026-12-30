import 'dart:async';
import 'dart:io';

import '../domain/lan_address.dart';
import '../domain/session_message.dart';

typedef HostCheck = bool Function(String host);

class SessionClient {
  SessionClient({HostCheck? hostCheck})
      : hostCheck = hostCheck ?? isAllowedConnectHost;

  final HostCheck hostCheck;
  WebSocket? _socket;
  final _messages = StreamController<SessionMessage>.broadcast();
  final _closed = StreamController<void>.broadcast();
  String? connectedHost;
  int _generation = 0;
  bool _ours = false;

  Stream<SessionMessage> get messages => _messages.stream;
  Stream<void> get closed => _closed.stream;
  bool get isOpen => _socket != null;

  Future<void> connect({
    required String host,
    required int port,
  }) async {
    await close();
    await _open(host: host, port: port);
  }

  Future<void> connectAny({
    required List<String> hosts,
    required int port,
    Duration timeout = const Duration(seconds: 3),
  }) async {
    await close();
    final allowed = _allowedHosts(hosts);
    Object? lastError;
    for (final host in allowed) {
      final attempt = _open(host: host, port: port);
      try {
        await attempt.timeout(timeout);
        return;
      } catch (error) {
        lastError = error;
        attempt.then((_) {}, onError: (_) {});
        await close();
      }
    }
    throw lastError ?? StateError('refused');
  }

  void send(SessionMessage message) {
    _socket?.add(message.encode());
  }

  Future<void> close() async {
    _ours = true;
    _generation += 1;
    final socket = _socket;
    _socket = null;
    connectedHost = null;
    try {
      await socket?.close();
    } catch (_) {}
    _ours = false;
  }

  Future<void> _open({
    required String host,
    required int port,
  }) async {
    if (!hostCheck(host)) {
      throw StateError('refused');
    }
    final generation = _generation;
    final socket = await WebSocket.connect(
      'ws://$host:$port/v1',
      protocols: const ['nunu.v1'],
    );
    if (generation != _generation) {
      await socket.close();
      throw StateError('closed');
    }
    socket.pingInterval = const Duration(seconds: 5);
    _socket = socket;
    connectedHost = host;
    socket.listen(
      (dynamic data) {
        if (data is! String) return;
        final message = parseSessionMessage(data);
        if (message != null) _messages.add(message);
      },
      onDone: () => _lost(socket),
      onError: (_) => _lost(socket),
    );
  }

  void _lost(WebSocket socket) {
    if (!identical(_socket, socket)) return;
    _socket = null;
    connectedHost = null;
    if (_ours) return;
    if (!_closed.isClosed) _closed.add(null);
  }

  List<String> _allowedHosts(List<String> hosts) {
    final out = <String>[];
    for (final host in hosts) {
      if (!hostCheck(host)) continue;
      if (out.contains(host)) continue;
      out.add(host);
      if (out.length == 4) break;
    }
    return out;
  }
}
