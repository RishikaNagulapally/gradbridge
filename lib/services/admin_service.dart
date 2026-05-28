import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/notification_model.dart';
import '../models/user_model.dart';

class AdminService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── Posts ───────────────────────────────────────────────────────────────
  Future<void> deletePost(String postId) async {
    await _db.collection('posts').doc(postId).delete();
  }

  // ─── Notifications ────────────────────────────────────────────────────────
  Future<void> postNotification({
    required UserModel admin,
    required String title,
    required String body,
    required String type,
  }) async {
    final notif = NotificationModel(
      id: '',
      title: title,
      body: body,
      postedByUid: admin.uid,
      postedByName: admin.name,
      postedByPhoto: admin.photoUrl,
      type: type,
      createdAt: DateTime.now(),
    );
    await _db.collection('notifications').add(notif.toFirestore());
  }

  Future<void> deleteNotification(String notifId) async {
    await _db.collection('notifications').doc(notifId).delete();
  }

  Stream<List<NotificationModel>> notificationsStream() {
    return _db
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((doc) => NotificationModel.fromFirestore(doc))
            .toList());
  }

  // ─── Users ────────────────────────────────────────────────────────────────
  Stream<List<UserModel>> allUsersStream() {
    return _db
        .collection('users')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
  }

  Future<void> updateUserRole(String uid, UserRole role) async {
    await _db.collection('users').doc(uid).update({'role': role.name});
  }

  Future<void> toggleUserVerification(String uid, bool verified) async {
    await _db
        .collection('users')
        .doc(uid)
        .update({'isVerified': verified});
  }
}