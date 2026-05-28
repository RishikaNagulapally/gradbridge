import 'package:cloud_firestore/cloud_firestore.dart';

class JobModel {
  final String id;
  final String authorUid;
  final String authorName;
  final String? authorPhoto;
  final String authorEmail; // taken from profile, locked
  final String title;
  final String company;
  final String location;
  final String type;
  final String description;
  final String contact;
  final String applyLink; // required job opening link
  final List<String> tags;
  final String? stipend;
  final DateTime createdAt;

  const JobModel({
    required this.id,
    required this.authorUid,
    required this.authorName,
    this.authorPhoto,
    required this.authorEmail,
    required this.title,
    required this.company,
    required this.location,
    required this.type,
    required this.description,
    required this.contact,
    required this.applyLink,
    this.tags = const [],
    this.stipend,
    required this.createdAt,
  });

  factory JobModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return JobModel(
      id: doc.id,
      authorUid: d['authorUid'] ?? '',
      authorName: d['authorName'] ?? '',
      authorPhoto: d['authorPhoto'],
      authorEmail: d['authorEmail'] ?? d['email'] ?? '',
      title: d['title'] ?? '',
      company: d['company'] ?? '',
      location: d['location'] ?? '',
      type: d['type'] ?? 'Full Time',
      description: d['description'] ?? '',
      contact: d['contact'] ?? '',
      applyLink: d['applyLink'] ?? d['email'] ?? '',
      tags: List<String>.from(d['tags'] ?? []),
      stipend: d['stipend'],
      createdAt: d['createdAt'] != null
          ? (d['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'authorUid': authorUid,
        'authorName': authorName,
        'authorPhoto': authorPhoto,
        'authorEmail': authorEmail,
        'title': title,
        'company': company,
        'location': location,
        'type': type,
        'description': description,
        'contact': contact,
        'applyLink': applyLink,
        'tags': tags,
        'stipend': stipend,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}