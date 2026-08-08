import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat_message.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static String getChatRoomId(String shopId, String vendorId) {
    return '${shopId}_$vendorId';
  }

  Stream<List<ChatRoom>> streamOwnerChatRooms(String ownerId) {
    return _firestore
        .collection('chat_rooms')
        .where('owner_id', isEqualTo: ownerId)
        .orderBy('last_message_at', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ChatRoom.fromFirestore(doc))
            .toList());
  }

  Stream<List<ChatMessage>> streamMessages(String chatRoomId) {
    return _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => ChatMessage.fromFirestore(doc))
            .toList());
  }

  Future<void> sendMessage({
    required String chatRoomId,
    required String shopId,
    required String ownerId,
    required String vendorId,
    required String vendorName,
    required String senderId,
    required String senderName,
    required String text,
  }) async {
    final roomRef = _firestore.collection('chat_rooms').doc(chatRoomId);
    final messagesRef = roomRef.collection('messages');

    final batch = _firestore.batch();

    batch.set(messagesRef.doc(), {
      'sender_id': senderId,
      'sender_name': senderName,
      'text': text,
      'timestamp': FieldValue.serverTimestamp(),
      'read': false,
    });

    final isOwner = senderId == ownerId;
    batch.set(roomRef, {
      'shop_id': shopId,
      'owner_id': ownerId,
      'vendor_id': vendorId,
      'vendor_name': vendorName,
      'last_message': text,
      'last_message_at': FieldValue.serverTimestamp(),
      'owner_unread': isOwner ? 0 : FieldValue.increment(1),
      'vendor_unread': isOwner ? FieldValue.increment(1) : 0,
    }, SetOptions(merge: true));

    await batch.commit();
  }

  Future<void> markAsRead(String chatRoomId, String userId, bool isOwner) async {
    final roomRef = _firestore.collection('chat_rooms').doc(chatRoomId);
    await roomRef.update({
      isOwner ? 'owner_unread' : 'vendor_unread': 0,
    });

    final unread = await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .where('read', isEqualTo: false)
        .where('sender_id', isNotEqualTo: userId)
        .get();

    final batch = _firestore.batch();
    for (final doc in unread.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  Future<void> deleteChatRoom(String chatRoomId) async {
    final messages = await _firestore
        .collection('chat_rooms')
        .doc(chatRoomId)
        .collection('messages')
        .get();

    final batch = _firestore.batch();
    for (final doc in messages.docs) {
      batch.delete(doc.reference);
    }
    batch.delete(_firestore.collection('chat_rooms').doc(chatRoomId));
    await batch.commit();
  }
}
