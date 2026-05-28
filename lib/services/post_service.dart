import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/post_model.dart';
import '../models/user_model.dart';

class PostService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ─── Cloudinary config ────────────────────────────────────────────────────
  static const _cloudName = 'dsaaklbin';
  static const _uploadPreset = 'hxwr6bz5';
  static const _uploadUrl =
      'https://api.cloudinary.com/v1_1/$_cloudName/image/upload';

  // ─── Stream posts ─────────────────────────────────────────────────────────
  Stream<List<PostModel>> postsStream() {
    return _db
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) =>
            s.docs.map((d) => PostModel.fromFirestore(d)).toList());
  }

  // ─── Upload image to Cloudinary ───────────────────────────────────────────
  Future<String> uploadImage(File imageFile) async {
    final request = http.MultipartRequest('POST', Uri.parse(_uploadUrl))
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = 'gradbridge/posts'
      ..files.add(await http.MultipartFile.fromPath(
        'file',
        imageFile.path,
      ));

    final response = await request.send();
    if (response.statusCode != 200) {
      throw Exception('Image upload failed: ${response.statusCode}');
    }

    final body = await response.stream.bytesToString();
    final json = jsonDecode(body) as Map<String, dynamic>;
    return json['secure_url'] as String;
  }

  // ─── Create post ──────────────────────────────────────────────────────────
  Future<void> createPost({
    required UserModel author,
    required String content,
    List<String> imageUrls = const [],
  }) async {
    await _db.collection('posts').add({
      'authorUid': author.uid,
      'authorName': author.name,
      'authorPhoto': author.photoUrl,
      'authorIsAlumni': author.isAlumni,
      'authorIsAdmin': author.isAdmin,
      'authorRole': author.isAdmin
          ? 'Admin • GradBridge'
          : author.isAlumni
              ? '${author.currentRole ?? 'Alumni'}'
                  '${author.currentCompany != null ? ' @ ${author.currentCompany}' : ''}'
              : 'Student • ${author.college}',
      'content': content,
      'imageUrls': imageUrls,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ─── Delete post ──────────────────────────────────────────────────────────
  Future<void> deletePost(PostModel post) async {
    // Just delete Firestore doc
    // (Cloudinary free tier doesn't support API delete)
    await _db.collection('posts').doc(post.id).delete();
  }
}