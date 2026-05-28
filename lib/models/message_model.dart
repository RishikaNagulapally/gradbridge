import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  final String id;
  final String senderId;
  final String senderName;
  final String? senderPhoto;
  final String text;
  final DateTime createdAt;
  final bool isRead;
  final bool deletedForEveryone;
  final List<String> deletedFor;

  const MessageModel({
    required this.id,
    required this.senderId,
    required this.senderName,
    this.senderPhoto,
    required this.text,
    required this.createdAt,
    this.isRead = false,
    this.deletedForEveryone = false,
    this.deletedFor = const [],
  });

  bool isDeletedFor(String uid) =>
      deletedForEveryone || deletedFor.contains(uid);

  factory MessageModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return MessageModel(
      id: doc.id,
      senderId: data['senderId'] ?? '',
      senderName: data['senderName'] ?? '',
      senderPhoto: data['senderPhoto'],
      text: data['text'] ?? '',
      createdAt: data['createdAt'] != null
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      isRead: data['isRead'] ?? false,
      deletedForEveryone: data['deletedForEveryone'] ?? false,
      deletedFor: List<String>.from(data['deletedFor'] ?? []),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'senderId': senderId,
        'senderName': senderName,
        'senderPhoto': senderPhoto,
        'text': text,
        'createdAt': Timestamp.fromDate(createdAt),
        'isRead': isRead,
        'deletedForEveryone': deletedForEveryone,
        'deletedFor': deletedFor,
      };
}

class ConversationModel {
  final String id;
  final List<String> participantIds;
  final Map<String, String> participantNames;
  final Map<String, String?> participantPhotos;
  final String lastMessage;
  final String lastMessageSenderId;
  final DateTime lastMessageAt;
  final Map<String, int> unreadCount;

  const ConversationModel({
    required this.id,
    required this.participantIds,
    required this.participantNames,
    required this.participantPhotos,
    required this.lastMessage,
    required this.lastMessageSenderId,
    required this.lastMessageAt,
    required this.unreadCount,
  });

  factory ConversationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ConversationModel(
      id: doc.id,
      participantIds: List<String>.from(data['participantIds'] ?? []),
      participantNames:
          Map<String, String>.from(data['participantNames'] ?? {}),
      participantPhotos:
          Map<String, String?>.from(data['participantPhotos'] ?? {}),
      lastMessage: data['lastMessage'] ?? '',
      lastMessageSenderId: data['lastMessageSenderId'] ?? '',
      lastMessageAt: data['lastMessageAt'] != null
          ? (data['lastMessageAt'] as Timestamp).toDate()
          : DateTime.now(),
      unreadCount: Map<String, int>.from(data['unreadCount'] ?? {}),
    );
  }

  String otherPersonName(String myUid) => participantNames.entries
      .firstWhere((e) => e.key != myUid,
          orElse: () => const MapEntry('', 'Unknown'))
      .value;

  String? otherPersonPhoto(String myUid) => participantPhotos.entries
      .firstWhere((e) => e.key != myUid,
          orElse: () => const MapEntry('', null))
      .value;

  String otherPersonId(String myUid) =>
      participantIds.firstWhere((id) => id != myUid, orElse: () => '');

  int myUnreadCount(String myUid) => unreadCount[myUid] ?? 0;
}