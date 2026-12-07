import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;

import 'api_service.dart';

class RealtimeService {
  late final io.Socket socket;

  RealtimeService({required String token}) {
    socket = io.io(
      ApiService.baseUrl,
      <String, dynamic>{
        'transports': ['websocket'],
        'autoConnect': false,
        'auth': {
          'token': token,
        },
      },
    );

    socket.onConnect((_) {
      debugPrint('StudyFlow: Socket.IO connected successfully');
    });

    socket.onConnectError((error) {
      debugPrint('StudyFlow: Socket.IO connection error: $error');
    });

    socket.onDisconnect((_) {
      debugPrint('StudyFlow: Socket.IO disconnected');
    });

    socket.connect();
  }

  void on(String event, Function(dynamic) callback) {
    socket.on(event, callback);
  }

  void off(String event, Function(dynamic) callback) {
    socket.off(event, callback);
  }

  void emit(String event, dynamic data) {
    socket.emit(event, data);
  }

  void disconnect() {
    socket.disconnect();
    socket.dispose();
  }
}
