import 'dart:typed_data';
import 'package:projectsocial/features/post/domain/entities/comment.dart';
import 'package:projectsocial/features/post/domain/entities/post.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

abstract class PostRepo {
  Future<List<Post>> fetchAllPosts();

  // เพิ่มพารามิเตอร์สื่อภาพ/วิดีโอให้รองรับทั้ง image & video
  Future<void> createPost(
    Post post, {
    Uint8List? imageBytes,
    String? imagePath,
    String? mediaType,
    Uint8List? videoBytes,
    String? videoFileName,
    String? videoPath,
  });

  Future<void> deletePost(String postId);
  Future<List<Post>> fetchPostsByUserId(String userId);
  Future<void> updatePostCaption(String postId, String newText);
  Future<void> toggleLikePost(String postId, String userId);
  Future<void> addComment(String postId, Comment comment);
  Future<void> deleteComment(String postId, String commentId);
  Future<void> reportPost(String postId, String reason);
  Future<void> setReaction(String postId, String userId, String emoji) async {
  final doc = FirebaseFirestore.instance.collection('posts').doc(postId);

  return FirebaseFirestore.instance.runTransaction((tx) async {
    final snap = await tx.get(doc);
    final data = snap.data() ?? {};

    Map<String, dynamic> reactions = Map<String, dynamic>.from(data['reactions'] ?? {});

    // ลบ reaction เก่าของ user ก่อน
    reactions.forEach((key, value) {
      reactions[key] = (value as List).where((u) => u != userId).toList();
    });

    // เพิ่ม reaction ใหม่
    reactions[emoji] = [...(reactions[emoji] ?? []), userId];

    tx.update(doc, {'reactions': reactions});
  });
}
}
