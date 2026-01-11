import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../services/api_service.dart';
import '../services/socket_service.dart';

class ChatScreen extends StatefulWidget {
  final String partnerId;
  final String partnerName;
  final String? existingConversationId;

  const ChatScreen({
    super.key,
    required this.partnerId,
    required this.partnerName,
    this.existingConversationId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final _storage = const FlutterSecureStorage();

  List<dynamic> _messages = [];
  String? _conversationId;
  String? _myId;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeChat();

    // Listen for incoming messages from Socket
    SocketService.socket?.on('message received', (data) {
      if (mounted) {
        // Only add if it belongs to THIS conversation
        if (data['conversation']['id'] == _conversationId) {
          setState(() {
            _messages.add(data);
          });
          _scrollToBottom();
        }
      }
    });
  }

  Future<void> _initializeChat() async {
    _myId = await _storage.read(key: 'userId');
    final token = await _storage.read(key: 'token');

    // 1. If we don't have a conversation ID, ask backend to Start/Get one
    if (widget.existingConversationId == null) {
      try {
        final response = await http.post(
          Uri.parse('${ApiService.baseUrl}/chat/conversation'),
          headers: {
            "Content-Type": "application/json",
            "Authorization": "Bearer $token",
          },
          body: jsonEncode({"partnerId": widget.partnerId}),
        );

        if (response.statusCode == 200 || response.statusCode == 201) {
          final data = jsonDecode(response.body);
          _conversationId = data['id'];
        }
      } catch (e) {
        print("Error starting chat: $e");
      }
    } else {
      _conversationId = widget.existingConversationId;
    }

    // 2. Fetch History
    if (_conversationId != null) {
      try {
        final response = await http.get(
          Uri.parse('${ApiService.baseUrl}/chat/messages/$_conversationId'),
          headers: {"Authorization": "Bearer $token"},
        );

        if (response.statusCode == 200) {
          setState(() {
            _messages = jsonDecode(response.body);
            _isLoading = false;
          });
          _scrollToBottom();
        }
      } catch (e) {
        print("Error fetching messages: $e");
      }
    }
  }

  void _scrollToBottom() {
    // Wait a bit for the list to render, then scroll
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage() async {
    if (_msgController.text.trim().isEmpty || _conversationId == null) return;

    final content = _msgController.text;
    _msgController.clear(); // Clear input immediately for better UX
    final token = await _storage.read(key: 'token');

    try {
      final response = await http.post(
        Uri.parse('${ApiService.baseUrl}/chat/message'),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "conversationId": _conversationId,
          "content": content,
        }),
      );

      if (response.statusCode == 201) {
        final newMessage = jsonDecode(response.body);
        setState(() {
          _messages.add(newMessage);
        });
        _scrollToBottom();
      }
    } catch (e) {
      print("Error sending message: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.partnerName)),
      body: Column(
        children: [
          // Message List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scrollController,
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isMe = msg['sender']['id'] == _myId;

                      return Align(
                        alignment: isMe
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(
                            vertical: 5,
                            horizontal: 10,
                          ),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isMe ? Colors.blue : Colors.grey[300],
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            msg['content'],
                            style: TextStyle(
                              color: isMe ? Colors.white : Colors.black,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Input Area
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgController,
                    decoration: const InputDecoration(
                      hintText: "Type a message...",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.blue),
                  onPressed: _sendMessage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
