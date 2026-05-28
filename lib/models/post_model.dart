import 'package:cloud_firestore/cloud_firestore.dart';

class PostModel {
  final String id;
  final String authorUid;
  final String authorName;
  final String? authorPhoto;
  final bool authorIsAlumni;
  final bool authorIsAdmin;
  final String authorRole;
  final String content;
  final List<String> imageUrls;
  final DateTime createdAt;

  const PostModel({
    required this.id,
    required this.authorUid,
    required this.authorName,
    this.authorPhoto,
    this.authorIsAlumni = false,
    this.authorIsAdmin = false,
    this.authorRole = '',
    required this.content,
    this.imageUrls = const [],
    required this.createdAt,
  });

  factory PostModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return PostModel(
      id: doc.id,
      authorUid: d['authorUid'] ?? '',
      authorName: d['authorName'] ?? '',
      authorPhoto: d['authorPhoto'],
      authorIsAlumni: d['authorIsAlumni'] ?? false,
      authorIsAdmin: d['authorIsAdmin'] ?? false,
      authorRole: d['authorRole'] ?? '',
      content: d['content'] ?? '',
      imageUrls: List<String>.from(d['imageUrls'] ?? []),
      createdAt: d['createdAt'] != null
          ? (d['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'authorUid': authorUid,
        'authorName': authorName,
        'authorPhoto': authorPhoto,
        'authorIsAlumni': authorIsAlumni,
        'authorIsAdmin': authorIsAdmin,
        'authorRole': authorRole,
        'content': content,
        'imageUrls': imageUrls,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}