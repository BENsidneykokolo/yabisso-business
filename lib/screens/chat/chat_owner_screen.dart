import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../models/chat_message.dart';
import '../../services/chat_service.dart';

const Color _primary = Color(0xFF00694C);
const Color _bg = Color(0xFFFCF9F8);

class ChatOwnerScreen extends StatefulWidget {
  final String shopId;
  final String ownerId;

  const ChatOwnerScreen({super.key, required this.shopId, required this.ownerId});

  @override
  State<ChatOwnerScreen> createState() => _ChatOwnerScreenState();
}

class _ChatOwnerScreenState extends State<ChatOwnerScreen> {
  final ChatService _chatService = ChatService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _primary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('Messages',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: StreamBuilder<List<ChatRoom>>(
        stream: _chatService.streamOwnerChatRooms(widget.ownerId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: _primary));
          }

          final rooms = snapshot.data ?? [];

          if (rooms.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text('Aucune conversation',
                      style: TextStyle(fontSize: 16, color: Colors.grey[500])),
                  const SizedBox(height: 8),
                  Text('Les messages des vendeurs\napparaîtront ici',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey[400])),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            itemCount: rooms.length,
            itemBuilder: (context, index) => _buildRoomCard(rooms[index]),
          );
        },
      ),
    );
  }

  Widget _buildRoomCard(ChatRoom room) {
    final hasUnread = room.ownerUnread > 0;
    return GestureDetector(
      onTap: () {
        _openChatRoom(room);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: hasUnread ? _primary.withValues(alpha: 0.04) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: hasUnread ? Border.all(color: _primary.withValues(alpha: 0.2)) : null,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: _primary.withValues(alpha: 0.12),
              child: Text(
                room.vendorName.isNotEmpty ? room.vendorName[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _primary),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(room.vendorName,
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: hasUnread ? FontWeight.w700 : FontWeight.w600,
                                color: const Color(0xFF1A1A1A))),
                      ),
                      Text(DateFormat('HH:mm').format(room.lastMessageAt),
                          style: TextStyle(fontSize: 11, color: Colors.grey[400])),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(room.lastMessage,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 13,
                                color: hasUnread ? const Color(0xFF1A1A1A) : Colors.grey[500],
                                fontWeight: hasUnread ? FontWeight.w600 : FontWeight.w400)),
                      ),
                      if (hasUnread) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: const BoxDecoration(color: _primary, shape: BoxShape.circle),
                          child: Text('${room.ownerUnread}',
                              style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openChatRoom(ChatRoom room) async {
    final prefs = await SharedPreferences.getInstance();
    final ownerName = prefs.getString('owner_name') ?? 'Propriétaire';
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _OwnerChatRoomWidget(
          chatService: _chatService,
          room: room,
          currentUserId: widget.ownerId,
          currentUserName: ownerName,
          ownerId: widget.ownerId,
          isOwner: true,
        ),
      ),
    );
  }
}

class _OwnerChatRoomWidget extends StatefulWidget {
  final ChatService chatService;
  final ChatRoom room;
  final String currentUserId;
  final String currentUserName;
  final String ownerId;
  final bool isOwner;

  const _OwnerChatRoomWidget({
    required this.chatService,
    required this.room,
    required this.currentUserId,
    required this.currentUserName,
    required this.ownerId,
    required this.isOwner,
  });

  @override
  State<_OwnerChatRoomWidget> createState() => _OwnerChatRoomWidgetState();
}

class _OwnerChatRoomWidgetState extends State<_OwnerChatRoomWidget> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.chatService.markAsRead(widget.room.id, widget.currentUserId, widget.isOwner);
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    widget.chatService.sendMessage(
      chatRoomId: widget.room.id,
      shopId: widget.room.shopId,
      ownerId: widget.room.ownerId,
      vendorId: widget.room.vendorId,
      vendorName: widget.room.vendorName,
      senderId: widget.currentUserId,
      senderName: widget.currentUserName,
      text: text,
    );

    _messageController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _primary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: Colors.white.withValues(alpha: 0.2),
              child: Text(
                widget.room.vendorName.isNotEmpty ? widget.room.vendorName[0].toUpperCase() : '?',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
              ),
            ),
            const SizedBox(width: 10),
            Text(widget.room.vendorName,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
          ],
        ),
        centerTitle: false,
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: widget.chatService.streamMessages(widget.room.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: _primary));
                }

                final messages = snapshot.data ?? [];

                if (messages.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey[300]),
                        const SizedBox(height: 12),
                        Text('Envoyez un message à ${widget.room.vendorName}',
                            style: TextStyle(fontSize: 14, color: Colors.grey[400])),
                      ],
                    ),
                  );
                }

                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
                  }
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderId == widget.currentUserId;
                    final showTime = index == 0 ||
                        (index > 0 && messages[index].timestamp.difference(messages[index - 1].timestamp).inMinutes > 5);

                    return Column(
                      children: [
                        if (showTime)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              _formatTime(msg.timestamp),
                              style: const TextStyle(fontSize: 11, color: Color(0xFF999999)),
                            ),
                          ),
                        _buildMessageBubble(msg, isMe),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage msg, bool isMe) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? _primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 4, offset: const Offset(0, 1))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMe)
              Text(msg.senderName,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _primary)),
            if (!isMe) const SizedBox(height: 2),
            Text(msg.text,
                style: TextStyle(fontSize: 14, color: isMe ? Colors.white : const Color(0xFF1A1A1A))),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(DateFormat('HH:mm').format(msg.timestamp),
                    style: TextStyle(fontSize: 10, color: isMe ? Colors.white60 : Colors.grey[400])),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  Icon(msg.read ? Icons.done_all : Icons.done,
                      size: 14, color: msg.read ? Colors.lightBlueAccent : Colors.white60),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 8,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 4, offset: const Offset(0, -2))],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(24),
              ),
              child: TextField(
                controller: _messageController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Écrire un message...',
                  hintStyle: TextStyle(color: Color(0xFFBBBBBB), fontSize: 14),
                  border: InputBorder.none,
                ),
                onSubmitted: (_) => _sendMessage(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 42,
            height: 42,
            decoration: const BoxDecoration(
              color: _primary,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white, size: 20),
              onPressed: _sendMessage,
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);

    if (msgDay == today) {
      return 'Aujourd\'hui ${DateFormat('HH:mm').format(dt)}';
    } else if (msgDay == today.subtract(const Duration(days: 1))) {
      return 'Hier ${DateFormat('HH:mm').format(dt)}';
    } else {
      return DateFormat('dd/MM/yyyy HH:mm').format(dt);
    }
  }
}
