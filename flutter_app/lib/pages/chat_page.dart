import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/socket_service.dart';
import '../services/api_service.dart';
import 'login_page.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final SocketService socketService = SocketService();
  final ApiService apiService = ApiService();

  final TextEditingController messageController = TextEditingController();

  Timer? _typingTimer;

  List<Map<String, dynamic>> messages = [];
  List<String> onlineUsers = [];

  Map<String, int> unreadCounts = {};

  String username = '';
  String? selectedUser;

  bool isLoadingMessages = false;
  bool isOtherTyping = false;
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    _initializeChat();
  }

  Future<void> _initializeChat() async {
    await loadUser();

    if (!mounted) return;

    await loadGlobalMessages();

    if (!mounted) return;

    try {
      await socketService.connect(
        onUsersList: (data) {
          if (!mounted || data is! List) return;

          final users = data.whereType<String>().toSet().toList();

          setState(() {
            onlineUsers = users;
          });
        },
        onMessage: (data) {
          if (!mounted || data is! Map) return;

          final message = Map<String, dynamic>.from(data);

          final sender = message['sender']?.toString() ?? '';
          final receiver = message['receiver']?.toString() ?? '';

          // Réception d'un message global.
          if (receiver == 'global') {
            if (selectedUser == null) {
              setState(() {
                messages.add(message);
              });
            }
            return;
          }

          // Vérifier si le message appartient
          // à la conversation actuellement ouverte.
          final isCurrentConversation =
              selectedUser != null &&
              ((sender == username && receiver == selectedUser) ||
                  (sender == selectedUser && receiver == username));

          if (isCurrentConversation) {
            setState(() {
              messages.add(message);
              isOtherTyping = false;
            });
            return;
          }

          // Nouveau message privé reçu ailleurs.
          if (receiver == username && sender != username) {
            setState(() {
              unreadCounts[sender] = (unreadCounts[sender] ?? 0) + 1;
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(
                      Icons.mark_chat_unread,
                      color: Color(0xFFFFD700),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nouveau message de $sender',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
                backgroundColor: const Color(0xFF29250F),
                duration: const Duration(seconds: 4),
                action: SnackBarAction(
                  label: 'VOIR',
                  textColor: const Color(0xFFFFD700),
                  onPressed: () {
                    openPrivateConversation(sender);
                  },
                ),
              ),
            );
          }
        },
        onUserTyping: (data) {
          if (!mounted || data is! Map) return;

          final sender = data['sender']?.toString() ?? '';

          if (sender.isEmpty || sender != selectedUser) return;

          setState(() {
            isOtherTyping = true;
          });
        },
        onUserStoppedTyping: (data) {
          if (!mounted || data is! Map) return;

          final sender = data['sender']?.toString() ?? '';

          if (sender.isEmpty || sender != selectedUser) return;

          setState(() {
            isOtherTyping = false;
          });
        },
      );
    } catch (e) {
      debugPrint('Erreur initialisation Socket.IO : $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connexion au chat impossible. Vérifie ta connexion.'),
        ),
      );
    }
  }

  // Récupération du compte connecté.
  Future<void> loadUser() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      username = prefs.getString('username') ?? 'Utilisateur';
    });
  }

  // Conversion des messages reçus depuis l'API.
  List<Map<String, dynamic>> convertMessages(List<dynamic> data) {
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  // Signaler que l'utilisateur écrit.
  void _handleTyping(String value) {
    final receiver = selectedUser;

    if (receiver == null || receiver.isEmpty) return;

    if (!_isTyping) {
      _isTyping = true;
      socketService.startTyping(receiver);
    }

    _typingTimer?.cancel();

    _typingTimer = Timer(const Duration(seconds: 2), () {
      _stopTyping();
    });
  }

  // Arrêter l'indicateur d'écriture.
  void _stopTyping() {
    _typingTimer?.cancel();
    _typingTimer = null;

    if (!_isTyping) return;

    _isTyping = false;

    final receiver = selectedUser;

    if (receiver != null) {
      socketService.stopTyping(receiver);
    }
  }

  // Chargement de l'historique global.
  Future<void> loadGlobalMessages() async {
    _stopTyping();

    setState(() {
      selectedUser = null;
      messages = [];
      isLoadingMessages = true;
      isOtherTyping = false;
    });

    try {
      final data = await apiService.getMessages();

      if (!mounted || selectedUser != null) return;

      setState(() {
        messages = convertMessages(data);
      });
    } catch (e) {
      debugPrint('Erreur chargement messages globaux : $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de charger le chat global.')),
      );
    } finally {
      if (mounted && selectedUser == null) {
        setState(() {
          isLoadingMessages = false;
        });
      }
    }
  }

  // Ouverture d'une conversation privée.
  Future<void> openPrivateConversation(String user) async {
    if (user == username) return;

    _stopTyping();

    setState(() {
      selectedUser = user;
      messages = [];
      isLoadingMessages = true;
      isOtherTyping = false;

      // Remise à zéro des messages non lus.
      unreadCounts[user] = 0;
    });

    try {
      final data = await apiService.getPrivateMessages(user);

      if (!mounted || selectedUser != user) return;

      setState(() {
        messages = convertMessages(data);
      });
    } catch (e) {
      debugPrint('Erreur chargement conversation privée : $e');

      if (!mounted || selectedUser != user) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible de charger cette conversation.'),
        ),
      );
    } finally {
      if (mounted && selectedUser == user) {
        setState(() {
          isLoadingMessages = false;
        });
      }
    }
  }

  // Déconnexion.
  Future<void> logout() async {
    _stopTyping();
    socketService.disconnect();

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  // Envoi d'un message global ou privé.
  void sendMessage() {
    final text = messageController.text.trim();

    if (text.isEmpty) return;

    if (!socketService.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Le chat n’est pas encore connecté.')),
      );
      return;
    }

    _stopTyping();

    final receiver = selectedUser ?? 'global';

    socketService.sendMessage({'receiver': receiver, 'message': text});

    messageController.clear();
  }

  // Affichage d'un message.
  Widget buildMessage(Map<String, dynamic> msg) {
    final sender = msg['sender']?.toString() ?? '';
    final content = msg['content']?.toString() ?? '';

    final isMe = sender == username;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: isMe ? const Color(0xFFFFD700) : const Color(0xFF232323),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sender,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isMe ? Colors.black : Colors.white,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  content,
                  style: TextStyle(
                    color: isMe ? Colors.black : Colors.white,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    socketService.disconnect();
    messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPrivate = selectedUser != null;

    return Scaffold(
      backgroundColor: const Color(0xFF0D0D0D),
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF171717),
        title: Text(
          isPrivate ? '⚜ ${selectedUser!.toUpperCase()} ⚜' : '⚜ CHAT GLOBAL ⚜',
          style: const TextStyle(
            color: Color(0xFFFFD700),
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Déconnexion',
            icon: const Icon(Icons.logout),
            onPressed: logout,
          ),
        ],
      ),
      body: Row(
        children: [
          // BARRE LATÉRALE.
          Container(
            width: 220,
            color: const Color(0xFF151515),
            child: Column(
              children: [
                const SizedBox(height: 12),

                // Accès au chat global.
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    selected: selectedUser == null,
                    selectedTileColor: const Color(0xFF29250F),
                    leading: const Icon(Icons.public, color: Color(0xFFFFD700)),
                    title: const Text(
                      'Chat global',
                      style: TextStyle(color: Colors.white),
                    ),
                    onTap: () => loadGlobalMessages(),
                  ),
                ),

                const Divider(color: Colors.white24),

                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'EN LIGNE (${onlineUsers.length})',
                    style: const TextStyle(
                      color: Color(0xFFFFD700),
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),

                // Liste des utilisateurs connectés.
                Expanded(
                  child: ListView.builder(
                    itemCount: onlineUsers.length,
                    itemBuilder: (context, index) {
                      final user = onlineUsers[index];
                      final isMe = user == username;
                      final isSelected = selectedUser == user;
                      final unreadCount = unreadCounts[user] ?? 0;

                      return Material(
                        color: Colors.transparent,
                        child: ListTile(
                          selected: isSelected,
                          selectedTileColor: const Color(0xFF29250F),
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: isMe
                                ? const Color(0xFFFFD700)
                                : Colors.green,
                            child: Text(
                              user.isNotEmpty
                                  ? user.substring(0, 1).toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: isMe ? Colors.black : Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            isMe ? '$user (Moi)' : user,
                            style: const TextStyle(color: Colors.white),
                          ),
                          subtitle: Text(
                            isMe ? 'Votre compte' : 'Disponible',
                            style: TextStyle(
                              color: isMe
                                  ? const Color(0xFFFFD700)
                                  : Colors.green,
                              fontSize: 11,
                            ),
                          ),
                          trailing: unreadCount > 0
                              ? CircleAvatar(
                                  radius: 12,
                                  backgroundColor: const Color(0xFFFFD700),
                                  child: Text(
                                    unreadCount > 99
                                        ? '99+'
                                        : unreadCount.toString(),
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                              : null,
                          onTap: isMe
                              ? null
                              : () => openPrivateConversation(user),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // ZONE DE DISCUSSION.
          Expanded(
            child: Column(
              children: [
                // En-tête de conversation.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  color: const Color(0xFF171717),
                  child: Row(
                    children: [
                      Icon(
                        isPrivate ? Icons.lock : Icons.public,
                        color: const Color(0xFFFFD700),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isPrivate
                              ? 'Conversation privée avec $selectedUser'
                              : 'Bienvenue dans le salon global',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Historique des messages.
                Expanded(
                  child: isLoadingMessages
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: Color(0xFFFFD700),
                          ),
                        )
                      : messages.isEmpty
                      ? Center(
                          child: Text(
                            isPrivate
                                ? 'Commencez votre conversation avec $selectedUser'
                                : 'Aucun message pour le moment.',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 15,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : ListView.builder(
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            return buildMessage(messages[index]);
                          },
                        ),
                ),

                // Indicateur d'écriture.
                if (isPrivate && isOtherTyping)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    color: const Color(0xFF171717),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.more_horiz,
                          color: Color(0xFFFFD700),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$selectedUser est en train d’écrire…',
                          style: const TextStyle(
                            color: Color(0xFFFFD700),
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Zone de saisie.
                Container(
                  color: const Color(0xFF171717),
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: messageController,
                          style: const TextStyle(color: Colors.white),
                          decoration: InputDecoration(
                            hintText: isPrivate
                                ? 'Écrire à $selectedUser...'
                                : 'Écrire un message...',
                            hintStyle: const TextStyle(color: Colors.grey),
                            filled: true,
                            fillColor: const Color(0xFF232323),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onChanged: _handleTyping,
                          onSubmitted: (_) => sendMessage(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.send),
                        color: const Color(0xFFFFD700),
                        onPressed: sendMessage,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
