import 'package:cloud_firestore/cloud_firestore.dart';

class SocialPage {
  final String id;
  final String name;
  final String description;
  final String ownerId;
  final String coverImageUrl;
  final List<String> followers;
  final DateTime createdAt;
  final DateTime updatedAt;

  SocialPage({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
    required this.coverImageUrl,
    required this.followers,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SocialPage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return SocialPage(
      id: doc.id,
      name: (d['name'] ?? '').toString(),
      description: (d['description'] ?? '').toString(),
      ownerId: (d['ownerId'] ?? '').toString(),
      coverImageUrl: (d['coverImageUrl'] ?? '').toString(),
      followers: List<String>.from(d['followers'] ?? const []),
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'description': description,
        'ownerId': ownerId,
        'coverImageUrl': coverImageUrl,
        'followers': followers,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': Timestamp.fromDate(updatedAt),
      };

  SocialPage copyWith({
    String? id,
    String? name,
    String? description,
    String? ownerId,
    String? coverImageUrl,
    List<String>? followers,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SocialPage(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      ownerId: ownerId ?? this.ownerId,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      followers: followers ?? this.followers,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
