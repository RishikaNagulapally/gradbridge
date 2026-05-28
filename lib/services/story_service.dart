import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/story_model.dart';
import '../models/user_model.dart';

class StoryService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const _cloudName = 'dsaaklbin';
  static const _uploadPreset = 'hxwr6bz5';
  static const _uploadUrl =
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload';

  // ─── Stream active stories ────────────────────────────────────────────────
  Stream<List<StoryModel>> storiesStream() {
    return _db
        .collection('stories')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((s) {
      final now = DateTime.now();
      return s.docs
          .map((d) => StoryModel.fromFirestore(d))
          .where((story) => story.expiresAt.isAfter(now))
          .toList();
    });
  }

  // ─── Upload image to Cloudinary ───────────────────────────────────────────
  Future<String> uploadImage(File imageFile) async {
    final request =
        http.MultipartRequest('POST', Uri.parse(_uploadUrl))
          ..fields['upload_preset'] = _uploadPreset
          ..fields['folder'] = 'gradbridge/stories'
          ..files.add(await http.MultipartFile.fromPath(
              'file', imageFile.path));

    final response = await request.send();
    if (response.statusCode != 200) {
      throw Exception('Upload failed: ${response.statusCode}');
    }
    final body = await response.stream.bytesToString();
    final json = jsonDecode(body) as Map<String, dynamic>;
    return json['secure_url'] as String;
  }

  // ─── Post story (expires after 24 hours) ─────────────────────────────────
  Future<void> createStory({
    required UserModel author,
    required File imageFile,
    String? caption,
  }) async {
    final imageUrl = await uploadImage(imageFile);
    final now = DateTime.now();
    await _db.collection('stories').add({
      'authorUid': author.uid,
      'authorName': author.name,
      'authorPhoto': author.photoUrl,
      'imageUrl': imageUrl,
      'caption': caption,
      'createdAt': Timestamp.fromDate(now),
      'expiresAt':
          Timestamp.fromDate(now.add(const Duration(hours: 24))),
      'viewedBy': <String>[],
    });
  }

  // ─── Mark story as viewed ─────────────────────────────────────────────────
  Future<void> markViewed(String storyId, String uid) async {
    await _db.collection('stories').doc(storyId).update({
      'viewedBy': FieldValue.arrayUnion([uid]),
    });
  }

  // ─── Delete a specific story ──────────────────────────────────────────────
  Future<void> deleteStory(String storyId) async {
    await _db.collection('stories').doc(storyId).delete();
  }

  // ─── Delete all expired stories (cleanup on refresh) ─────────────────────
  Future<void> deleteExpiredStories() async {
    final now = Timestamp.fromDate(DateTime.now());
    final snap = await _db
        .collection('stories')
        .where('expiresAt', isLessThan: now)
        .get();
    for (final doc in snap.docs) {
      await doc.reference.delete();
    }
  }
}