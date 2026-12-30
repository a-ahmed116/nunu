import 'dart:async';
import 'dart:io';

import '../domain/lan_address.dart';
import '../domain/session_message.dart';

class SessionClient {
  WebSocket? _socket;
  final _messages = StreamController<SessionMessage>.broadcast();

  Stream<SessionMessage> get messages => _messages.stream;
  bool get isOpen => _socket != null;

  Future<void> connect({
    required String host,
    required int port,
  }) async {
    await close();
    if (!isAllowedConnectHost(host)) {
      throw StateError('refused');
    }
    final socket = await WebSocket.connect(
      'ws://$host:$port/v1',
      protocols: const ['nunu.v1'],
    );
    socket.pingInterval = const Duration(seconds: 5);
    _socket = socket;
    socket.listen(
      (dynamic data) {
        if (data is! String) return;
        final message = parseSessionMessage(data);
        if (message != null) _messages.add(message);
      },
      onDone: () {
        if (identical(_socket, socket)) _socket = null;
      },
    );
  }

  void send(SessionMessage message) {
    _socket?.add(message.encode());
  }

  Future<void> close() async {
    final socket = _socket;
    _socket = null;
    await socket?.close();
  }
}
