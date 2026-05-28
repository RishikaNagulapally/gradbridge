import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String postedByUid;
  final String postedByName;
  final String? postedByPhoto;
  final String type; // 'announcement', 'event', 'alert'
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.postedByUid,
    required this.postedByName,
    this.postedByPhoto,
    this.type = 'announcement',
    required this.createdAt,
  });

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return NotificationModel(
      id: doc.id,
      title: d['title'] ?? '',
      body: d['body'] ?? '',
      postedByUid: d['postedByUid'] ?? '',
      postedByName: d['postedByName'] ?? '',
      postedByPhoto: d['postedByPhoto'],
      type: d['type'] ?? 'announcement',
      createdAt: (d['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'title': title,
        'body': body,
        'postedByUid': postedByUid,
        'postedByName': postedByName,
        'postedByPhoto': postedByPhoto,
        'type': type,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}