import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentFirebaseUser => _auth.currentUser;

  // ─── Google Sign-In ──────────────────────────────────────────────────────
  Future<User?> signInWithGoogle() async {
    final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;

    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );

    final userCredential =
        await _auth.signInWithCredential(credential);
    return userCredential.user;
  }

  // ─── Check if Firestore profile exists ───────────────────────────────────
  Future<bool> userProfileExists(String uid) async {
    try {
      final doc = await _db
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 8));
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  // ─── Create Firestore profile ─────────────────────────────────────────────
  Future<UserModel> createUserProfile({
    required User firebaseUser,
    required UserRole role,
    required String college,
    String? department,
    String? graduationYear,
    String? currentCompany,
    String? currentPosition,
  }) async {
    final user = UserModel(
      uid: firebaseUser.uid,
      name: firebaseUser.displayName ?? '',
      email: firebaseUser.email ?? '',
      photoUrl: firebaseUser.photoURL,
      role: role,
      college: college,
      department: department,
      graduationYear: graduationYear,
      currentCompany: currentCompany,
      currentRole: currentPosition,
      isVerified: true, // All users auto-verified
      createdAt: DateTime.now(),
    );

    await _db
        .collection('users')
        .doc(firebaseUser.uid)
        .set(user.toFirestore())
        .timeout(const Duration(seconds: 10));

    return user;
  }

  // ─── Fetch Firestore profile ──────────────────────────────────────────────
  Future<UserModel> fetchUser(String uid) async {
    final doc = await _db
        .collection('users')
        .doc(uid)
        .get()
        .timeout(const Duration(seconds: 10));
    if (!doc.exists) throw Exception('User profile not found.');
    return UserModel.fromFirestore(doc);
  }

  // ─── Real-time stream of user document ───────────────────────────────────
  // Any change in Firestore (e.g. admin changes role) instantly updates the app
  Stream<UserModel?> userDocStream(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .snapshots()
        .map((doc) => doc.exists ? UserModel.fromFirestore(doc) : null);
  }

  // ─── Sign out ────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }
}