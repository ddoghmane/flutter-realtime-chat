import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/socket_service.dart';
import '../services/api_service.dart';
import 'login_page.dart';

const Color _background = Color(0xFF0B1020);
const Color _surface = Color(0xFF151D32);
const Color _surfaceLight = Color(0xFF202A40);
const Color _primary = Color(0xFF8B5CF6);
const Color _accent = Color(0xFF38BDF8);
const Color _muted = Color(0xFF94A3B8);

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final SocketService socketService = SocketService();
  final ApiService apiService = ApiService();
  final TextEditingController messageController = TextEditingController();

  final ScrollController _scrollController = ScrollController();

  Timer? _typingTimer;

  List<Map<String, dynamic>> messages = [];
  List<String> onlineUsers = [];
  Map<String, int> unreadCounts = {};

  String username = '';
  String? selectedUser;

  bool isLoadingMessages = false;
  bool isOtherTyping = false;
  bool _isTyping = false;

  bool get isPrivate => selectedUser != null;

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

          if (receiver == username && sender != username) {
            final messageId = message['_id']?.toString() ?? '';
            if (messageId.isNotEmpty) {
              socketService.markMessageDelivered(messageId);
            }
          }

          if (receiver == 'global') {
            if (selectedUser == null) {
              setState(() {
                messages.add(message);
              });
              _scrollToBottom();
            }
            return;
          }

          final isCurrentConversation =
              selectedUser != null &&
              ((sender == username && receiver == selectedUser) ||
                  (sender == selectedUser && receiver == username));

          if (isCurrentConversation) {
            setState(() {
              messages.add(message);
              isOtherTyping = false;
            });
            _scrollToBottom();

            if (sender == selectedUser && receiver == username) {
              socketService.markConversationRead(sender);
            }

            return;
          }

          if (receiver == username && sender != username) {
            setState(() {
              unreadCounts[sender] = (unreadCounts[sender] ?? 0) + 1;
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Row(
                  children: [
                    const Icon(Icons.mark_chat_unread, color: _accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nouveau message de $sender',
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
                backgroundColor: _surfaceLight,
                duration: const Duration(seconds: 4),
                action: SnackBarAction(
                  label: 'VOIR',
                  textColor: _accent,
                  onPressed: () => openPrivateConversation(sender),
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
        onMessageStatusUpdated: (data) {
          if (!mounted || data is! Map) return;

          final update = Map<String, dynamic>.from(data);
          final id = update['_id']?.toString();

          if (id == null) return;

          final index = messages.indexWhere(
            (message) => message['_id']?.toString() == id,
          );

          if (index == -1) return;

          setState(() {
            messages[index]['deliveredAt'] = update['deliveredAt'];
            messages[index]['readAt'] = update['readAt'];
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

  Future<void> loadUser() async {
    final prefs = await SharedPreferences.getInstance();

    if (!mounted) return;

    setState(() {
      username = prefs.getString('username') ?? 'Utilisateur';
    });
  }

  List<Map<String, dynamic>> convertMessages(List<dynamic> data) {
    return data.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  void _handleTyping(String value) {
    final receiver = selectedUser;

    if (receiver == null || receiver.isEmpty) return;

    if (!_isTyping) {
      _isTyping = true;
      socketService.startTyping(receiver);
    }

    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), _stopTyping);
  }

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

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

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
      _scrollToBottom();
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

  Future<void> openPrivateConversation(String user) async {
    if (user == username) return;

    _stopTyping();

    setState(() {
      selectedUser = user;
      messages = [];
      isLoadingMessages = true;
      isOtherTyping = false;
      unreadCounts[user] = 0;
    });

    try {
      final data = await apiService.getPrivateMessages(user);

      if (!mounted || selectedUser != user) return;

      setState(() {
        messages = convertMessages(data);
      });

      socketService.markConversationRead(user);
      _scrollToBottom();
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

  Widget buildMessage(Map<String, dynamic> msg) {
    final sender = msg['sender']?.toString() ?? '';
    final content = msg['content']?.toString() ?? '';
    final isMe = sender == username;
    final isDelivered = msg['deliveredAt'] != null;
    final isRead = msg['readAt'] != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[_avatar(sender, radius: 16), const SizedBox(width: 9)],
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 17,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  gradient: isMe
                      ? const LinearGradient(
                          colors: [Color(0xFF8B5CF6), Color(0xFF7044C8)],
                        )
                      : null,
                  color: isMe ? null : _surfaceLight,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(20),
                    topRight: const Radius.circular(20),
                    bottomLeft: Radius.circular(isMe ? 20 : 5),
                    bottomRight: Radius.circular(isMe ? 5 : 20),
                  ),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.06),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isMe ? 'Vous' : sender,
                      style: TextStyle(
                        color: isMe ? const Color(0xFFE9D5FF) : _accent,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      content,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        height: 1.4,
                      ),
                    ),
                    if (isMe && isPrivate) ...[
                      const SizedBox(height: 7),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Icon(
                          isDelivered ? Icons.done_all : Icons.done,
                          size: 15,
                          color: isRead ? _accent : const Color(0xFFD8CCEF),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (isMe) ...[
            const SizedBox(width: 9),
            _avatar(username, radius: 16),
          ],
        ],
      ),
    );
  }

  Widget _avatar(String name, {double radius = 20}) {
    final initial = name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?';

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFF33245C),
      child: Text(
        initial,
        style: const TextStyle(
          color: Color(0xFFD8B4FE),
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildSidebar({bool compact = false}) {
    return Container(
      width: compact ? null : 260,
      color: _surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(colors: [_primary, _accent]),
                  ),
                  child: const Icon(Icons.forum_rounded, color: Colors.white),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Realtime Chat',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'MESSAGERIE',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 10,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _sidebarItem(
              icon: Icons.public_rounded,
              title: 'Chat global',
              selected: selectedUser == null,
              onTap: () {
                loadGlobalMessages();
                if (compact) Navigator.pop(context);
              },
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
            child: Text(
              'CONTACTS EN LIGNE',
              style: TextStyle(
                color: _muted,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.4,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF22C55E),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${onlineUsers.length} utilisateur(s)',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: onlineUsers.length,
              itemBuilder: (context, index) {
                final user = onlineUsers[index];
                final isMe = user == username;
                final isSelected = selectedUser == user;
                final unreadCount = unreadCounts[user] ?? 0;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Material(
                    color: isSelected
                        ? const Color(0xFF292044)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: isMe
                          ? null
                          : () {
                              openPrivateConversation(user);
                              if (compact) Navigator.pop(context);
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 11,
                        ),
                        child: Row(
                          children: [
                            Stack(
                              children: [
                                _avatar(user, radius: 19),
                                Positioned(
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF22C55E),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _surface,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isMe ? '$user (Moi)' : user,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    isMe ? 'Votre compte' : 'En ligne',
                                    style: const TextStyle(
                                      color: _muted,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (unreadCount > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: _primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  unreadCount > 99
                                      ? '99+'
                                      : unreadCount.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _surfaceLight,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  _avatar(username, radius: 18),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      username,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Déconnexion',
                    onPressed: logout,
                    icon: const Icon(
                      Icons.logout_rounded,
                      color: _muted,
                      size: 19,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sidebarItem({
    required IconData icon,
    required String title,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? const Color(0xFF292044) : Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: selected ? _primary : _muted, size: 20),
              const SizedBox(width: 12),
              Text(
                title,
                style: TextStyle(
                  color: selected ? Colors.white : _muted,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConversationHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 17),
      decoration: const BoxDecoration(
        color: _surface,
        border: Border(
          bottom: BorderSide(color: Color(0xFF27334D), width: 0.6),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFF292044),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              isPrivate ? Icons.lock_rounded : Icons.public_rounded,
              color: _primary,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isPrivate ? selectedUser! : 'Salon général',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isPrivate
                      ? 'Conversation privée'
                      : 'Échangez avec les utilisateurs connectés',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
              ],
            ),
          ),
          if (isPrivate)
            TextButton.icon(
              onPressed: loadGlobalMessages,
              icon: const Icon(Icons.public_rounded, size: 17),
              label: const Text('Chat global'),
              style: TextButton.styleFrom(
                foregroundColor: _accent,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    if (!isPrivate || !isOtherTyping) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
      color: _surface,
      child: Row(
        children: [
          const Icon(Icons.more_horiz, color: _accent, size: 20),
          const SizedBox(width: 9),
          Text(
            '$selectedUser est en train d’écrire…',
            style: const TextStyle(
              color: _accent,
              fontSize: 12,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComposer() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 13, 18, 17),
      decoration: const BoxDecoration(
        color: _surface,
        border: Border(top: BorderSide(color: Color(0xFF27334D), width: 0.6)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: messageController,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: isPrivate
                    ? 'Écrire à $selectedUser...'
                    : 'Écrire un message...',
                hintStyle: const TextStyle(color: _muted, fontSize: 13),
                filled: true,
                fillColor: _surfaceLight,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(
                    color: Colors.white.withValues(alpha: 0.05),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: _primary, width: 1.2),
                ),
              ),
              onChanged: _handleTyping,
              onSubmitted: (_) => sendMessage(),
            ),
          ),
          const SizedBox(width: 11),
          Container(
            width: 49,
            height: 49,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_primary, Color(0xFF7044C8)],
              ),
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: _primary.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: IconButton(
              tooltip: 'Envoyer',
              onPressed: sendMessage,
              icon: const Icon(
                Icons.send_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessages() {
    if (isLoadingMessages) {
      return const Center(child: CircularProgressIndicator(color: _primary));
    }

    if (messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: const Color(0xFF292044),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Icon(
                Icons.forum_outlined,
                color: _primary,
                size: 30,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              isPrivate
                  ? 'Commencez votre conversation avec $selectedUser'
                  : 'Bienvenue dans le salon global',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 7),
            const Text(
              'Envoyez votre premier message.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 18),
      itemCount: messages.length,
      itemBuilder: (context, index) {
        return buildMessage(messages[index]);
      },
    );
  }

  @override
  void dispose() {
    _typingTimer?.cancel();
    socketService.disconnect();
    messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 760;

    return Scaffold(
      backgroundColor: _background,
      drawer: compact
          ? Drawer(
              backgroundColor: _surface,
              child: SafeArea(child: _buildSidebar(compact: true)),
            )
          : null,
      appBar: AppBar(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        elevation: 0,
        titleSpacing: compact ? 0 : 24,
        title: const Text(
          'Realtime Chat',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (compact)
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Contacts',
                onPressed: () => Scaffold.of(context).openDrawer(),
                icon: const Icon(Icons.people_alt_outlined),
              ),
            ),
          if (!compact)
            Padding(
              padding: const EdgeInsets.only(right: 20),
              child: Center(
                child: Row(
                  children: [
                    const Icon(Icons.circle, color: Color(0xFF22C55E), size: 9),
                    const SizedBox(width: 7),
                    Text(
                      '$username connecté',
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      body: Row(
        children: [
          if (!compact) _buildSidebar(),
          Expanded(
            child: Column(
              children: [
                _buildConversationHeader(),
                Expanded(child: _buildMessages()),
                _buildTypingIndicator(),
                _buildComposer(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
