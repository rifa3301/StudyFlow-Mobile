import 'package:socket_io_client/socket_io_client.dart' as IO;

import 'api_service.dart';

class RealtimeService {
  late final IO.Socket socket;

  RealtimeService({required String token}) {
    socket = IO.io(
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
      print('StudyFlow: Socket.IO connected successfully');
    });

    socket.onConnectError((error) {
      print('StudyFlow: Socket.IO connection error: $error');
    });

    socket.onDisconnect((_) {
      print('StudyFlow: Socket.IO disconnected');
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