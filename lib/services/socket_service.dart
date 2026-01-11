import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'notification_service.dart';

class SocketService {
  static IO.Socket? socket;
  // Use your IP
  static const String _serverUrl = 'http://192.168.0.103:3000';

  static void connectAndListen(String userId) {
    if (socket != null && socket!.connected) return;

    socket = IO.io(
      _serverUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );

    socket!.connect();

    socket!.onConnect((_) {
      print('Connected to Socket Server');
      socket!.emit('setup', {'id': userId});
    });

    // ✅ GLOBAL LISTENER FOR NOTIFICATIONS
    socket!.on('message received', (data) {
      print("New Message Received in Background Listener");

      // Data structure: { content: "Hello", sender: { username: "John" } }
      String senderName = data['sender']['username'] ?? "New Message";
      String content = data['content'] ?? "";

      // Show Notification
      NotificationService.showNotification(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000, // Unique ID
        title: senderName,
        body: content,
      );
    });

    socket!.onDisconnect((_) => print('Disconnected'));
  }

  static void disconnect() {
    if (socket != null) {
      socket!.disconnect();
    }
  }
}
