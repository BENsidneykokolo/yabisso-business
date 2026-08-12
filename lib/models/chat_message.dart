import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String senderId;
  final String senderName;
  final String text;
  final DateTime timestamp;
  final bool read;

  ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.text,
    required this.timestamp,
    this.read = false,
  });

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ChatMessage(
      id: doc.id,
      senderId: data['sender_id'] ?? '',
      senderName: data['sender_name'] ?? '',
      text: data['text'] ?? '',
      timestamp: (data['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      read: data['read'] ?? false,
    );
  }
}

class ChatRoom {
  final String id;
  final String shopId;
  final String ownerId;
  final String vendorId;
  final String vendorName;
  final String lastMessage;
  final DateTime lastMessageAt;
  final int ownerUnread;
  final int vendorUnread;

  ChatRoom({
    required this.id,
    required this.shopId,
    required this.ownerId,
    required this.vendorId,
    required this.vendorName,
    this.lastMessage = '',
    required this.lastMessageAt,
    this.ownerUnread = 0,
    this.vendorUnread = 0,
  });

  factory ChatRoom.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return ChatRoom(
      id: doc.id,
      shopId: data['shop_id'] ?? '',
      ownerId: data['owner_id'] ?? '',
      vendorId: data['vendor_id'] ?? '',
      vendorName: data['vendor_name'] ?? '',
      lastMessage: data['last_message'] ?? '',
      lastMessageAt: (data['last_message_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      ownerUnread: data['owner_unread'] ?? 0,
      vendorUnread: data['vendor_unread'] ?? 0,
    );
  }
}
