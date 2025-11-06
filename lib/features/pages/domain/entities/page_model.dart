import 'package:cloud_firestore/cloud_firestore.dart';

class PageModel {
  final String id;
  final String ownerId;
  final String name;
  final String description;
  final String coverImageUrl;
  final List<String> followers;
  final int followerCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  PageModel({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.description,
    required this.coverImageUrl,
    required this.followers,
    required this.followerCount,
    this.createdAt,
    this.updatedAt,
  });

  factory PageModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return PageModel(
      id: doc.id,
      ownerId: (data['ownerId'] ?? '') as String,
      name: (data['name'] ?? '') as String,
      description: (data['description'] ?? '') as String,
      coverImageUrl: (data['coverImageUrl'] ?? '') as String,
      followers: List<String>.from(data['followers'] ?? const []),
      followerCount: (data['followerCount'] ?? 0) as int,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

class PagePost {
  final String id;
  final String pageId;
  final String ownerId;
  final String text;
  final String? imageUrl;
  final DateTime? createdAt;
  final int likeCount;
  final int commentCount;
  final List<String> likedBy; // เก็บ uid ที่กดไลก์ (เลือกได้ จะเปิด/ปิดก็ได้)

  PagePost({
    required this.id,
    required this.pageId,
    required this.ownerId,
    required this.text,
    this.imageUrl,
    this.createdAt,
    this.likeCount = 0,
    this.commentCount = 0,
    this.likedBy = const [],
  });

  factory PagePost.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return PagePost(
      id: doc.id,
      pageId: (data['pageId'] ?? '') as String,
      ownerId: (data['ownerId'] ?? '') as String,
      text: (data['text'] ?? '') as String,
      imageUrl: data['imageUrl'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      likeCount: (data['likeCount'] ?? 0) as int,
      commentCount: (data['commentCount'] ?? 0) as int,
      likedBy: List<String>.from(data['likedBy'] ?? const []),
    );
  }
}

class PageComment {
  final String id;
  final String postId;
  final String userId;
  final String userName;
  final String userProfileImage;
  final String text;
  final DateTime? createdAt;

  PageComment({
    required this.id,
    required this.postId,
    required this.userId,
    required this.userName,
    required this.userProfileImage,
    required this.text,
    this.createdAt,
  });

  factory PageComment.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return PageComment(
      id: doc.id,
      postId: (data['postId'] ?? '') as String,
      userId: (data['userId'] ?? '') as String,
      userName: data['userName'] ?? 'User',
      userProfileImage: data['userProfileImage'] ?? '',
      text: (data['text'] ?? '') as String,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}
