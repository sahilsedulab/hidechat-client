import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../services/api_service.dart';
import '../services/socket_service.dart';
import 'login_screen.dart';
import 'users_screen.dart';
import 'chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<dynamic> _conversations = [];
  bool _isLoading = true;
  final _storage = const FlutterSecureStorage();
  String? _myId;

  @override
  void initState() {
    super.initState();
    _loadMyId();
    _fetchConversations();
  }

  Future<void> _loadMyId() async {
    _myId = await _storage.read(key: 'userId');
  }

  Future<void> _fetchConversations() async {
    try {
      final token = await _storage.read(key: 'token');
      final response = await http.get(
        Uri.parse('${ApiService.baseUrl}/chat/conversations'),
        headers: {"Authorization": "Bearer $token"},
      );

      if (response.statusCode == 200) {
        setState(() {
          _conversations = jsonDecode(response.body);
          _isLoading = false;
        });
      }
    } catch (e) {
      print("Error fetching conversations: $e");
    }
  }

  void _logout() async {
    SocketService.disconnect();
    await _storage.deleteAll();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("My Chats"),
        actions: [
          IconButton(
            onPressed: _fetchConversations,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout)),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _conversations.isEmpty
          ? const Center(child: Text("No chats yet. Click + to start one!"))
          : ListView.builder(
              itemCount: _conversations.length,
              itemBuilder: (context, index) {
                final convo = _conversations[index];

                // Logic to find "The Other Person" in the conversation
                final otherUser = (convo['users'] as List).firstWhere(
                  (u) => u['id'] != _myId,
                  orElse: () => {'username': 'Unknown', 'id': ''},
                );

                return ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text(otherUser['username']),
                  subtitle: const Text("Tap to chat"),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          partnerId: otherUser['id'],
                          partnerName: otherUser['username'],
                          existingConversationId:
                              convo['id'], // Pass ID if we have it
                        ),
                      ),
                    ).then(
                      (_) => _fetchConversations(),
                    ); // Refresh when coming back
                  },
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const UsersScreen()),
          );
        },
      ),
    );
  }
}
