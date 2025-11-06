import 'dart:typed_data';
import 'dart:io' show File;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:projectsocial/features/post/domain/entities/comment.dart';
import 'package:projectsocial/features/post/domain/entities/post.dart';
import 'package:projectsocial/features/post/domain/repos/post_repo.dart';

class FirebasePostRepo implements PostRepo {
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  FirebasePostRepo({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _posts => _db.collection('posts');

  // ---------- เดาชนิดสื่อ ----------
  String _inferMediaType({
    String? hintMediaType, // 'image' | 'video'
    String? filePath,
    Uint8List? bytes,
    String? filename,
  }) {
    if (hintMediaType == 'image' || hintMediaType == 'video') return hintMediaType!;
    final path = filePath ?? filename;
    final ext = path != null ? p.extension(path).toLowerCase() : '';

    if (ext == '.mp4' || ext == '.mov' || ext == '.webm' || ext == '.mkv') return 'video';
    if (ext == '.jpg' || ext == '.jpeg' || ext == '.png' || ext == '.gif' || ext == '.webp' || ext == '.heic') {
      return 'image';
    }

    final mime = lookupMimeType(path ?? '', headerBytes: bytes);
    if (mime != null) {
      if (mime.startsWith('video/')) return 'video';
      if (mime.startsWith('image/')) return 'image';
    }
    return 'image';
  }

  // ---------- อัปโหลดขึ้น Storage แล้วคืน URL ----------
  Future<String?> _uploadToStorage({
    required String postId,
    required String mediaType, // 'image' | 'video'
    String? filePath,
    Uint8List? bytes,
    String? filename,
  }) async {
    if (filePath == null && bytes == null) return null;

    final rawExt = p.extension(filePath ?? filename ?? '').toLowerCase().replaceAll('.', '');
    final safeExt = rawExt.isEmpty ? (mediaType == 'video' ? 'mp4' : 'jpg') : rawExt;

    final folder = mediaType == 'video' ? 'posts/videos' : 'posts/images';
    final objectPath = '$folder/$postId.$safeExt';
    final ref = _storage.ref().child(objectPath);

    UploadTask task;
    if (bytes != null) {
      task = ref.putData(bytes);
    } else {
      task = ref.putFile(File(filePath!));
    }

    final snap = await task.whenComplete(() {});
    return snap.ref.getDownloadURL();
  }

  // ========== ตรงสัญญากับ PostRepo ==========
  @override
  Future<void> createPost(
    Post post, {
    Uint8List? imageBytes,
    String? imagePath,
    String? mediaType,
    Uint8List? videoBytes,
    String? videoFileName,
    String? videoPath,
  }) async {
    try {
      // 1) ดูว่ามีไฟล์ไหม
      final hasImage = imageBytes != null || (imagePath != null && imagePath.isNotEmpty);
      final hasVideo = videoBytes != null || (videoPath != null && videoPath.isNotEmpty);

      // 2) ถ้า “ไม่มีไฟล์” → เก็บเป็นข้อความล้วน
      if (!hasImage && !hasVideo) {
        final map = post.toJson();
        map['mediaType'] = 'none';
        map['mediaUrl']  = '';
        map['imageUrl']  = map['imageUrl'] ?? '';
        await _posts.doc(post.id).set(map);
        return;
      }

      // 3) ตัดสินชนิดสื่อและอัปโหลด
      String decidedType;
      if (hasImage && !hasVideo) {
        decidedType = _inferMediaType(hintMediaType: mediaType ?? 'image', filePath: imagePath);
      } else if (!hasImage && hasVideo) {
        decidedType = _inferMediaType(hintMediaType: mediaType ?? 'video', filePath: videoPath, filename: videoFileName);
      } else {
        decidedType = _inferMediaType(hintMediaType: mediaType ?? 'video'); // ถ้ามีทั้งคู่ ให้วิดีโอมาก่อน
      }

      String? downloadUrl;
      if (decidedType == 'video') {
        downloadUrl = await _uploadToStorage(
          postId: post.id,
          mediaType: 'video',
          filePath: videoPath,
          bytes: videoBytes,
          filename: videoFileName,
        );
      } else {
        downloadUrl = await _uploadToStorage(
          postId: post.id,
          mediaType: 'image',
          filePath: imagePath,
          bytes: imageBytes,
        );
      }

      // 4) เขียน Firestore
      final map = post.toJson();
      map['mediaType'] = decidedType;
      map['mediaUrl']  = downloadUrl ?? '';
      map['imageUrl']  = (decidedType == 'image') ? (downloadUrl ?? '') : (map['imageUrl'] ?? '');

      await _posts.doc(post.id).set(map);
    } catch (e) {
      throw Exception('Error creating post: $e');
    }
  }

   @override
  Future<void> updatePostCaption(String postId, String newText) async {
    await _db.collection('posts').doc(postId).update({
      'text': newText,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deletePost(String postId) async {
    try {
      await _posts.doc(postId).delete();
    } catch (e) {
      throw Exception("Error deleting post: $e");
    }
  }

  @override
  Future<List<Post>> fetchAllPosts() async {
    try {
      final qs = await _posts.orderBy('timestamp', descending: true).get();
      return qs.docs.map((d) => Post.fromJson(d.data())).toList();
    } catch (e) {
      throw Exception("Error fetching posts: $e");
    }
  }

  @override
  Future<List<Post>> fetchPostsByUserId(String userId) async {
    try {
      final qs = await _posts
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .get();
      return qs.docs.map((d) => Post.fromJson(d.data())).toList();
    } catch (e) {
      throw Exception("Error fetching posts by user: $e");
    }
  }

  @override
  Future<void> toggleLikePost(String postId, String userId) async {
    try {
      await _db.runTransaction((tx) async {
        final ref = _posts.doc(postId);
        final snap = await tx.get(ref);
        if (!snap.exists) throw Exception("Post not found");

        final data = snap.data()!;
        final List<dynamic> likesDyn = (data['likes'] ?? []) as List<dynamic>;
        final likes = likesDyn.map((e) => e.toString()).toList();

        if (likes.contains(userId)) {
          tx.update(ref, {'likes': FieldValue.arrayRemove([userId])});
        } else {
          tx.update(ref, {'likes': FieldValue.arrayUnion([userId])});
        }
      });
    } catch (e) {
      throw Exception("Error toggling like: $e");
    }
  }

  @override
  Future<void> addComment(String postId, Comment comment) async {
    try {
      await _posts.doc(postId).update({
        'comments': FieldValue.arrayUnion([comment.toJson()])
      });
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') {
        throw Exception("Post not found");
      }
      throw Exception("Error adding comment: ${e.message}");
    } catch (e) {
      throw Exception("Error adding comment: $e");
    }
  }

  @override
  Future<void> deleteComment(String postId, String commentId) async {
    try {
      await _db.runTransaction((tx) async {
        final ref = _posts.doc(postId);
        final snap = await tx.get(ref);
        if (!snap.exists) throw Exception("Post not found");

        final data = snap.data()!;
        final List<dynamic> commentsDyn = (data['comments'] ?? []) as List<dynamic>;

        final kept = commentsDyn.where((c) {
          final m = Map<String, dynamic>.from(c as Map);
          return (m['id']?.toString() ?? '') != commentId;
        }).toList();

        tx.update(ref, {'comments': kept});
      });
    } catch (e) {
      throw Exception("Error deleting comment: $e");
    }
  }

  // ---------- รีพอร์ตโพสต์ + ตั้งสถานะให้เบลอ ----------
  @override
  Future<void> reportPost(String postId, String reason) async {
    try {
      final postRef = _posts.doc(postId);
      await _db.runTransaction((tx) async {
        // บันทึกเหตุผลรีพอร์ตลง subcollection
        final repRef = postRef.collection('reports').doc();
        tx.set(repRef, {
          'reason': reason,
          'createdAt': FieldValue.serverTimestamp(),
        });

        // นับจำนวนรีพอร์ตทั้งหมด แล้วอัปเดตสถานะบนโพสต์
        final reportsSnap = await postRef.collection('reports').get();
        final count = reportsSnap.docs.length;

        tx.update(postRef, {
          'flagged': true,                 // ให้ UI เบลอทันที
          'reportsCount': count,           // เก็บยอด
          'lastReportReason': reason,      // optional
          'updatedAt': FieldValue.serverTimestamp(),
        });
      });
    } catch (e) {
      throw Exception("Failed to report post: $e");
    }
  }
  @override
Future<void> setReaction(String postId, String emoji, String userId) async {
  final doc = _posts.doc(postId);

  await _db.runTransaction((transaction) async {
    final snap = await transaction.get(doc);
    if (!snap.exists) return;

    final data = snap.data() as Map<String, dynamic>;
    final reactions = (data['reactions'] ?? {}) as Map<String, dynamic>;

    // list ของ user ที่กด emoji นี้
    final users = List<String>.from(reactions[emoji] ?? []);

    if (users.contains(userId)) {
      // ถ้ากดซ้ำ → เอาออก
      users.remove(userId);
    } else {
      // ถ้ายังกด → เพิ่ม
      users.add(userId);
    }

    reactions[emoji] = users;

    transaction.update(doc, {'reactions': reactions});
  });
}
}
