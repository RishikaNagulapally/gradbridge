import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { student, alumni, admin }

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String? photoUrl;
  final UserRole role;
  final String college;
  final String? department;
  final String? graduationYear;   // alumni only
  final String? currentCompany;  // alumni only
  final String? currentRole;     // alumni only
  final String? bio;
  final bool isVerified;         // alumni verification status
  final DateTime createdAt;

  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.photoUrl,
    required this.role,
    required this.college,
    this.department,
    this.graduationYear,
    this.currentCompany,
    this.currentRole,
    this.bio,
    this.isVerified = false,
    required this.createdAt,
  });

  bool get isAlumni => role == UserRole.alumni;
  bool get isStudent => role == UserRole.student;
  bool get isAdmin => role == UserRole.admin;

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: doc.id,
      name: data['name'] ?? '',
      email: data['email'] ?? '',
      photoUrl: data['photoUrl'],
      role: UserRole.values.firstWhere(
        (r) => r.name == (data['role'] as String? ?? '').trim().toLowerCase(),
        orElse: () => UserRole.student,
      ),
      college: data['college'] ?? '',
      department: data['department'],
      graduationYear: data['graduationYear'],
      currentCompany: data['currentCompany'],
      currentRole: data['currentRole'],
      bio: data['bio'],
      isVerified: data['isVerified'] ?? false,
      createdAt: (data['createdAt'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'photoUrl': photoUrl,
      'role': role.name,
      'college': college,
      'department': department,
      'graduationYear': graduationYear,
      'currentCompany': currentCompany,
      'currentRole': currentRole,
      'bio': bio,
      'isVerified': isVerified,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  UserModel copyWith({
    String? name,
    String? photoUrl,
    String? department,
    String? graduationYear,
    String? currentCompany,
    String? currentRole,
    String? bio,
    bool? isVerified,
  }) {
    return UserModel(
      uid: uid,
      name: name ?? this.name,
      email: email,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role,
      college: college,
      department: department ?? this.department,
      graduationYear: graduationYear ?? this.graduationYear,
      currentCompany: currentCompany ?? this.currentCompany,
      currentRole: currentRole ?? this.currentRole,
      bio: bio ?? this.bio,
      isVerified: isVerified ?? this.isVerified,
      createdAt: createdAt,
    );
  }
}