import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/message_model.dart';
import '../models/user_model.dart';

class MessagingService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  String _conversationId(String uid1, String uid2) {
    final sorted = [uid1, uid2]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  Future<String> getOrCreateConversation({
    required UserModel me,
    required UserModel other,
  }) async {
    final convId = _conversationId(me.uid, other.uid);
    final ref = _db.collection('conversations').doc(convId);
    final doc = await ref.get();
    if (!doc.exists) {
      await ref.set({
        'participantIds': [me.uid, other.uid],
        'participantNames': {me.uid: me.name, other.uid: other.name},
        'participantPhotos': {
          me.uid: me.photoUrl,
          other.uid: other.photoUrl
        },
        'lastMessage': '',
        'lastMessageSenderId': '',
        'lastMessageAt': FieldValue.serverTimestamp(),
        'unreadCount': {me.uid: 0, other.uid: 0},
      });
    }
    return convId;
  }

  Future<void> sendMessage({
    required String conversationId,
    required UserModel sender,
    required String receiverId,
    required String text,
  }) async {
    final batch = _db.batch();
    final convRef = _db.collection('conversations').doc(conversationId);
    final msgRef = convRef.collection('messages').doc();

    batch.set(msgRef, {
      'senderId': sender.uid,
      'senderName': sender.name,
      'senderPhoto': sender.photoUrl,
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'isRead': false,
      'deletedFor': <String>[],    // uids who deleted for themselves only
      'deletedForEveryone': false, // true = deleted for all
    });

    batch.update(convRef, {
      'lastMessage': text,
      'lastMessageSenderId': sender.uid,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'unreadCount.$receiverId': FieldValue.increment(1),
    });

    await batch.commit();
  }

  // ─── Delete for everyone (sender only, within 10 mins) ───────────────────
  Future<void> deleteForEveryone({
    required String conversationId,
    required String messageId,
  }) async {
    await _db
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .doc(messageId)
        .update({
      'deletedForEveryone': true,
      'text': 'This message was deleted',
    });
  }

  // ─── Delete for me only ───────────────────────────────────────────────────
  Future<void> deleteForMe({
    required String conversationId,
    required String messageId,
    required String myUid,
  }) async {
    await _db
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .doc(messageId)
        .update({
      'deletedFor': FieldValue.arrayUnion([myUid]),
    });
  }

  Future<void> markAsRead({
    required String conversationId,
    required String myUid,
  }) async {
    await _db.collection('conversations').doc(conversationId).update({
      'unreadCount.$myUid': 0,
    });
  }

  Stream<List<ConversationModel>> conversationsStream(String uid) {
    return _db
        .collection('conversations')
        .where('participantIds', arrayContains: uid)
        .orderBy('lastMessageAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => ConversationModel.fromFirestore(doc))
            .toList());
  }

  Stream<List<MessageModel>> messagesStream(String conversationId) {
    return _db
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => MessageModel.fromFirestore(doc))
            .toList());
  }

  // ─── Search users — shows ALL users (case-insensitive) ───────────────────
  Future<List<UserModel>> searchUsers({
    required String query,
    required String myUid,
  }) async {
    if (query.trim().isEmpty) return [];

    // Fetch all users and filter client-side for case-insensitive search
    final snap = await _db.collection('users').get();
    final q = query.trim().toLowerCase();

    return snap.docs
        .map((doc) => UserModel.fromFirestore(doc))
        .where((u) =>
            u.uid != myUid &&
            (u.name.toLowerCase().contains(q) ||
             u.email.toLowerCase().contains(q) ||
             u.college.toLowerCase().contains(q)))
        .toList();
  }
}