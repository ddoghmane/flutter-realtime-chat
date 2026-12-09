import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as socket_io;

import 'auth_service.dart';

class SocketService {
  socket_io.Socket? _socket;

  final AuthService _authService = AuthService();

  bool get isConnected => _socket?.connected ?? false;

  Future<void> connect({
    required Function(dynamic) onUsersList,
    required Function(dynamic) onMessage,
  }) async {
    final token = await _authService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Aucun jeton JWT disponible. Reconnecte-toi.');
    }

    _socket = socket_io.io(
      'http://localhost:3000',
      socket_io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .enableForceNew()
          .disableAutoConnect()
          .build(),
    );

    // Écouteurs installés avant la connexion.
    _socket!.on('usersList', onUsersList);
    _socket!.on('newPrivateMessage', onMessage);

    _socket!.onConnect((_) {
      debugPrint('Socket connecté et authentifié');
    });

    _socket!.onDisconnect((_) {
      debugPrint('Socket déconnecté');
    });

    _socket!.onConnectError((error) {
      debugPrint('Erreur de connexion Socket.IO : $error');
    });

    _socket!.on('messageError', (error) {
      debugPrint('Erreur message : $error');
    });

    _socket!.connect();
  }

  void sendMessage(Map<String, dynamic> data) {
    if (!isConnected) {
      debugPrint('Impossible d’envoyer : Socket.IO non connecté.');
      return;
    }

    _socket!.emit('sendMessage', data);
  }

  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
  }
}
