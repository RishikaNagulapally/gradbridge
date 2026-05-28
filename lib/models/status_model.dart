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
  final int likeCount;
  final List<String> likedBy;
  final int commentCount;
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
    this.likeCount = 0,
    this.likedBy = const [],
    this.commentCount = 0,
    required this.createdAt,
  });

  bool isLikedBy(String uid) => likedBy.contains(uid);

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
      likeCount: d['likeCount'] ?? 0,
      likedBy: List<String>.from(d['likedBy'] ?? []),
      commentCount: d['commentCount'] ?? 0,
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
        'likeCount': likeCount,
        'likedBy': likedBy,
        'commentCount': commentCount,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}

class CommentModel {
  final String id;
  final String authorUid;
  final String authorName;
  final String? authorPhoto;
  final String text;
  final DateTime createdAt;

  const CommentModel({
    required this.id,
    required this.authorUid,
    required this.authorName,
    this.authorPhoto,
    required this.text,
    required this.createdAt,
  });

  factory CommentModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return CommentModel(
      id: doc.id,
      authorUid: d['authorUid'] ?? '',
      authorName: d['authorName'] ?? '',
      authorPhoto: d['authorPhoto'],
      text: d['text'] ?? '',
      createdAt: d['createdAt'] != null
          ? (d['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }
}