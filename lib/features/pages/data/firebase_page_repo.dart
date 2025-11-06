import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../pages/domain/entities/page_model.dart';
import '../../pages/domain/repos/page_repo.dart';

class FirebasePageRepo implements PageRepo {
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  /* ========================= Pages ========================= */

  @override
  Stream<List<PageModel>> streamAllPages() {
    return _db
        .collection('pages')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((q) => q.docs.map((d) => PageModel.fromDoc(d)).toList());
  }

  @override
  Stream<PageModel?> streamPage(String id) {
    return _db.collection('pages').doc(id).snapshots().map(
          (d) => d.exists ? PageModel.fromDoc(d) : null,
        );
  }

  @override
  Future<String> createPage({
    required String ownerId,
    required String name,
    required String description,
    String? coverImageUrl,
  }) async {
    final ref = _db.collection('pages').doc();
    await ref.set({
      'ownerId': ownerId,
      'name': name,
      'description': description,
      'coverImageUrl': coverImageUrl ?? '',
      'followers': <String>[],
      'followerCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  @override
  Future<void> toggleFollow({
    required String pageId,
    required String userId,
  }) async {
    final ref = _db.collection('pages').doc(pageId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data() ?? {};
      final followers = List<String>.from(data['followers'] ?? []);
      final isFollowing = followers.contains(userId);
      tx.update(ref, {
        'followers': isFollowing
            ? FieldValue.arrayRemove([userId])
            : FieldValue.arrayUnion([userId]),
        'followerCount': FieldValue.increment(isFollowing ? -1 : 1),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> updatePage(PageModel page) async {
    await _db.collection('pages').doc(page.id).update({
      'name': page.name,
      'description': page.description,
      'coverImageUrl': page.coverImageUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /* ========================= Cover ========================= */

  @override
  Future<String> uploadCover(String pageId, File file) async {
    final ref =
        _storage.ref('pages/$pageId/cover_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putFile(file);
    final url = await ref.getDownloadURL();
    await _db.collection('pages').doc(pageId).update({
      'coverImageUrl': url,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return url;
  }

  /* ========================= Posts ========================= */

  @override
  Future<String> uploadPostImage(String pageId, File file) async {
    final ref =
        _storage.ref('pages/$pageId/posts/${DateTime.now().millisecondsSinceEpoch}.jpg');
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  @override
  Future<void> createPost({
    required String pageId,
    required String ownerId,
    required String text,
    String? imageUrl,
  }) async {
    final col = _db.collection('pages').doc(pageId).collection('posts');
    await col.add({
      'pageId': pageId,
      'ownerId': ownerId,
      'text': text,
      'imageUrl': imageUrl,
      'createdAt': FieldValue.serverTimestamp(),
      // init counters
      'likeCount': 0,
      'commentCount': 0,
      'likedBy': <String>[],
    });
    await _db.collection('pages').doc(pageId).update({
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Stream<List<PagePost>> streamPosts(String pageId) {
    return _db
        .collection('pages')
        .doc(pageId)
        .collection('posts')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((q) => q.docs.map((d) => PagePost.fromDoc(d)).toList());
  }

  /* ========================= Likes ========================= */

  @override
  Future<void> toggleLike({
    required String pageId,
    required String postId,
    required String userId,
  }) async {
    final doc = _db.collection('pages').doc(pageId).collection('posts').doc(postId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(doc);
      final data = snap.data() ?? {};
      final likedBy = List<String>.from(data['likedBy'] ?? []);
      final hasLiked = likedBy.contains(userId);
      tx.update(doc, {
        'likedBy': hasLiked
            ? FieldValue.arrayRemove([userId])
            : FieldValue.arrayUnion([userId]),
        'likeCount': FieldValue.increment(hasLiked ? -1 : 1),
      });
    });
  }

  /* ========================= Comments ========================= */

  // helper path ของคอมเมนต์ (ใช้ร่วมกัน)
  CollectionReference<Map<String, dynamic>> _comments(String pageId, String postId) =>
      _db
          .collection('pages')
          .doc(pageId)
          .collection('posts')
          .doc(postId)
          .collection('comments');

  @override
Future<void> addComment({
  required String pageId,
  required String postId,
  required String userId,
  required String text,
}) async {
  final col = _comments(pageId, postId);

  // อ่านข้อมูลผู้ใช้ก่อนโพสต์คอมเมนต์
  final userSnap = await _db.collection('users').doc(userId).get();
  final userName = userSnap.data()?['name'] ?? 'User';
  final userProfileImage = userSnap.data()?['profileImageUrl'] ?? '';

  final batch = _db.batch();
  final cRef = col.doc();

  batch.set(cRef, {
    'id': cRef.id,
    'postId': postId,
    'userId': userId,
    'userName': userName,
    'userProfileImage': userProfileImage,
    'text': text,
    'createdAt': FieldValue.serverTimestamp(),
  });

  final postRef = _db.collection('pages').doc(pageId).collection('posts').doc(postId);
  batch.update(postRef, {
    'commentCount': FieldValue.increment(1),
  });

  await batch.commit();
}

  @override
Stream<List<PageComment>> streamComments({
  required String pageId,
  required String postId,
}) {
  return _comments(pageId, postId)
      .orderBy('createdAt', descending: false)
      .snapshots()
      .map((q) => q.docs.map((d) => PageComment.fromDoc(d)).toList());
}

// 2) streamCommentsPreview: (ดึงล่าสุด N อัน แล้วกลับเป็นเก่า -> ใหม่)
Stream<List<PageComment>> streamCommentsPreview({
  required String pageId,
  required String postId,
  int limit = 3,
}) {
  return _comments(pageId, postId)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((snap) => snap.docs.map((d) => PageComment.fromDoc(d)).toList())
      .map((list) => list.reversed.toList());
}

  @override
  Future<void> deletePost({
    required String pageId,
    required String postId,
    String? imageUrl,
  }) async {
    await _db
        .collection('pages')
        .doc(pageId)
        .collection('posts')
        .doc(postId)
        .delete();

    // อัปเดต updatedAt ของเพจ (ให้เรียงล่าสุด)
    await _db.collection('pages').doc(pageId).update({
      'updatedAt': FieldValue.serverTimestamp(),
    });

    // ลบไฟล์รูปใน Storage ถ้าโพสต์นี้มีรูป
    if (imageUrl != null && imageUrl.isNotEmpty) {
      try {
        final ref = _storage.refFromURL(imageUrl);
        await ref.delete();
      } catch (_) {
        // เงียบไว้ ถ้าลบไม่ได้ก็ไม่ให้พัง
      }
    }
  }
    // ===== ลบเพจ (พร้อมโพสต์ + รูปทั้งหมด) =====
  @override
  Future<void> deletePage(String pageId) async {
    final pageRef = _db.collection('pages').doc(pageId);

    // 1. ลบโพสต์ทั้งหมดภายใต้เพจ
    final posts = await pageRef.collection('posts').get();
    for (final post in posts.docs) {
      // ลบคอมเมนต์ของแต่ละโพสต์
      final comments = await post.reference.collection('comments').get();
      for (final c in comments.docs) {
        await c.reference.delete();
      }

      // ลบรูปใน Storage ถ้ามี
      final data = post.data();
      final imageUrl = data['imageUrl'];
      if (imageUrl != null && imageUrl is String && imageUrl.isNotEmpty) {
        try {
          final ref = _storage.refFromURL(imageUrl);
          await ref.delete();
        } catch (_) {}
      }

      await post.reference.delete();
    }

    // 2. ลบรูปปกของเพจถ้ามี
    final pageSnap = await pageRef.get();
    final cover = pageSnap.data()?['coverImageUrl'];
    if (cover != null && cover is String && cover.isNotEmpty) {
      try {
        final ref = _storage.refFromURL(cover);
        await ref.delete();
      } catch (_) {}
    }

    // 3. ลบเอกสารเพจออกจาก Firestore
    await pageRef.delete();
  }

}
