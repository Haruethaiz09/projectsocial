import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:projectsocial/features/post/domain/entities/comment.dart';
import 'package:projectsocial/features/post/domain/entities/post.dart';
import 'package:projectsocial/features/post/domain/repos/post_repo.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_states.dart';
import 'package:projectsocial/features/storage/domain/storage_repo.dart';

class PostCubit extends Cubit<PostState> {
  final PostRepo postRepo;
  final StorageRepo storageRepo;

  PostCubit({
    required this.postRepo,
    required this.storageRepo,
  }) : super(PostsInitial());

  /// CREATE POST (รองรับ none/image/video)
  ///
  /// - mediaType: 'none' | 'image' | 'video'
  /// - เว็บ: ใช้ imageBytes / videoBytes (+ videoFileName)
  /// - มือถือ: ใช้ imagePath / videoPath
  Future<void> createPost(
    Post post, {
    // image
    String? imagePath,
    Uint8List? imageBytes,

    // video
    String? videoPath,
    Uint8List? videoBytes,
    String? videoFileName,

    String mediaType = 'none',
  }) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        emit(PostsError("User not logged in"));
        return;
      }

      // สร้างชื่อที่จะแสดง
      final displayName = currentUser.displayName;
      final email = currentUser.email;
      final fallbackName =
          post.userName.trim().isNotEmpty ? post.userName : (email ?? "Anonymous");
      final userName =
          (displayName != null && displayName.trim().isNotEmpty) ? displayName : fallbackName;

      String? mediaUrl;       // URL ของรูป/วิดีโอที่อัปโหลดแล้ว
      String? thumbnailUrl;   // ใช้ในอนาคต ถ้ามี thumbnail วิดีโอ

      // อัปโหลดสื่อ (ถ้ามี)
      if (mediaType == 'image') {
        emit(PostsUploading());
        if (imagePath != null && imagePath.isNotEmpty) {
          mediaUrl = await storageRepo.uploadPostImageMobile(imagePath, post.id);
        } else if (imageBytes != null) {
          mediaUrl = await storageRepo.uploadPostImageWeb(imageBytes, post.id);
        } else {
          emit(PostsError("No image provided"));
          return;
        }
      } else if (mediaType == 'video') {
        emit(PostsUploading());
        if (videoPath != null && videoPath.isNotEmpty) {
          mediaUrl = await storageRepo.uploadPostVideoMobile(videoPath, post.id);
        } else if (videoBytes != null) {
          // ตั้งชื่อไฟล์ถ้าไม่ได้ส่งมา
          final name = videoFileName ?? 'video_${post.id}.mp4';
          mediaUrl = await storageRepo.uploadPostVideoWeb(videoBytes, post.id, fileName: name);
        } else {
          emit(PostsError("No video provided"));
          return;
        }

        // ถ้ามี method ทำ thumbnail ใน StorageRepo ค่อยใช้งาน
        // thumbnailUrl = await storageRepo.getVideoThumbnail(mediaUrl);
      } else {
        // none → โพสต์ข้อความล้วน
        if (post.text.trim().isEmpty) {
          emit(PostsError("Post text is empty"));
          return;
        }
      }

      // ประกอบโพสต์ใหม่ด้วยข้อมูลผู้ใช้จริง + ฟิลด์สื่อ
      final newPost = post.copyWith(
        userId: currentUser.uid,
        userName: userName,
        // ต้องมีใน Post model ของคุณ
        mediaType: mediaType,            // 'none' | 'image' | 'video'
        mediaUrl: mediaUrl ?? '',        // แทนที่ imageUrl เดิม
        thumbnailUrl: thumbnailUrl,      // nullable ได้
      );

      // บันทึกผ่าน repo (เผื่อฝั่ง repo จะอัปโหลดเอง/เขียนฟิลด์เพิ่ม)
      await postRepo.createPost(
        newPost,
        imageBytes: imageBytes,
        imagePath: imagePath,
        videoBytes: videoBytes,
        videoPath: videoPath,
        videoFileName: videoFileName,
        mediaType: mediaType,
      );

      await fetchAllPosts();
    } catch (e) {
      emit(PostsError("Failed to create post: $e"));
    }
  }

  Future<void> fetchAllPosts() async {
    try {
      emit(PostsLoading());
      final posts = await postRepo.fetchAllPosts();
      emit(PostsLoaded(posts));
    } catch (e) {
      emit(PostsError("Failed to fetch posts: $e"));
    }
  }

  Future<void> deletePost(String postId) async {
    try {
      await postRepo.deletePost(postId);
      await fetchAllPosts();
    } catch (e) {
      emit(PostsError("Failed to delete post: $e"));
    }
  }

  /// Like/Unlike แบบ Optimistic + พยายาม sync ไปยัง Repo
  Future<void> toggleLikePost(String postId, String userId) async {
    // 1) optimistic update ใน state ก่อน (ของเดิมคุณ)
    final prevState = state;
    if (prevState is PostsLoaded) {
      final posts = List<Post>.from(prevState.posts);
      final index = posts.indexWhere((p) => p.id == postId);
      if (index != -1) {
        final post = posts[index];
        final liked = post.likes.contains(userId);

        final updatedLikes = liked
            ? post.likes.where((id) => id != userId).toList()
            : [...post.likes, userId];

        final updatedPost = post.copyWith(likes: updatedLikes);
        posts[index] = updatedPost;

        emit(PostsLoaded(posts));
      }
    }

    // 2) พยายาม sync ไปยัง repo ถ้ามีเมธอดนี้
    try {
      // ถ้า PostRepo ของคุณมีเมธอดนี้ ให้ใช้งาน
      await postRepo.toggleLikePost(postId, userId);
      return;
    } catch (_) {
      // ถ้าไม่มีหรือ error → fallback ไปอัปเดต Firestore ให้เลย
      try {
        final ref = FirebaseFirestore.instance.collection('posts').doc(postId);
        await FirebaseFirestore.instance.runTransaction((tx) async {
          final snap = await tx.get(ref);
          if (!snap.exists) return;
          final likes = (snap.data()?['likes'] ?? []) as List<dynamic>;
          final liked = likes.map((e) => e.toString()).contains(userId);
          tx.update(ref, {
            'likes': liked
                ? FieldValue.arrayRemove([userId])
                : FieldValue.arrayUnion([userId]),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        });
      } catch (e) {
        // ถ้า sync backend ไม่สำเร็จ อาจ roll-back state กลับ (ถ้าต้องการ)
        // ตอนนี้ขอ log ไว้ก่อน
        // print('toggleLike fallback Firestore error: $e');
      }
    }
  }

  Future<void> addComment(String postId, Comment comment) async {
    try {
      await postRepo.addComment(postId, comment);
      await fetchAllPosts();
    } catch (e) {
      emit(PostsError("Failed to add comment: $e"));
    }
  }

  Future<void> deleteComment(String postId, String commentId) async {
    try {
      await postRepo.deleteComment(postId, commentId);
      await fetchAllPosts();
    } catch (e) {
      emit(PostsError("Failed to delete comment: $e"));
    }
  }

  Future<void> reportPost(String postId, String reason) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      emit(PostReportLoading());
      await postRepo.reportPost(postId, reason);
      emit(PostReportSuccess());
      fetchAllPosts();
    } catch (e) {
      emit(PostReportError('Failed to report post: $e'));
    }
  }

  // ===== NEW: แก้ไขแคปชันโพสต์ (เฉพาะเจ้าของ) =====
  Future<void> updatePostCaption({
    required String postId,
    required String newText,
  }) async {
    try {
      final me = FirebaseAuth.instance.currentUser;
      if (me == null) {
        emit(PostsError("User not logged in"));
        return;
      }

      // อ่านโพสต์เพื่อเช็คเจ้าของก่อน (กัน user ฝั่ง client เรียกมั่ว)
      final postRef = FirebaseFirestore.instance.collection('posts').doc(postId);
      final snap = await postRef.get();
      if (!snap.exists) {
        emit(PostsError("Post not found"));
        return;
      }
      final ownerId = (snap.data()?['userId'] ?? '').toString();
      if (ownerId != me.uid) {
        emit(PostsError("Permission denied"));
        return;
      }

      // พยายามเรียกผ่าน Repo ก่อน (ถ้ามี)
      bool updatedViaRepo = false;
      try {
        await postRepo.updatePostCaption(postId, newText);
        updatedViaRepo = true;
      } catch (_) {
        // ถ้าไม่มี/ไม่รองรับ → ตกมาใช้ Firestore ตรง ๆ
      }

      if (!updatedViaRepo) {
        await postRef.update({
          'text': newText,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // อัปเดต state ปัจจุบันให้ทันที
      final st = state;
      if (st is PostsLoaded) {
        final list = List<Post>.from(st.posts);
        final idx = list.indexWhere((p) => p.id == postId);
        if (idx >= 0) {
          list[idx] = list[idx].copyWith(text: newText);
          emit(PostsLoaded(list));
        }
      }
    } catch (e) {
      emit(PostsError("Failed to update caption: $e"));
    }
  }

  // ===== Privacy helpers (ถ้าหน้า UI ใช้) =====
  Future<bool> checkIfProfileIsPrivate(String postUserId) async {
    final userDoc =
        await FirebaseFirestore.instance.collection('users').doc(postUserId).get();
    return userDoc['isPrivate'] ?? false;
  }

  Future<bool> isFollowing(String currentUserId, String postUserId) async {
    final userDoc =
        await FirebaseFirestore.instance.collection('users').doc(currentUserId).get();
    final List followingList = userDoc['following'] ?? [];
    return followingList.contains(postUserId);
  }

  Future<bool> canViewPost(String postUserId) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return false;

    final userDoc =
        await FirebaseFirestore.instance.collection('users').doc(postUserId).get();
    final isPrivate = userDoc.data()?['isPrivate'] ?? false;

    if (isPrivate) {
      final followingList = userDoc.data()?['following'] ?? [];
      return followingList.contains(currentUser.uid);
    }
    return true;
  }

  Future<void> toggleReaction({
  required String postId,
  required String emoji,
  required String userId,
}) async {
  try {
    final postRef = FirebaseFirestore.instance.collection('posts').doc(postId);
    final postSnap = await postRef.get();

    if (!postSnap.exists) return;

    final data = postSnap.data() as Map<String, dynamic>;
    Map<String, dynamic> reactions = Map<String, dynamic>.from(data['reactions'] ?? {});

    List<dynamic> users = List<dynamic>.from(reactions[emoji] ?? []);

    // ถ้ากด emoji เดิม = เอาออก
    if (users.contains(userId)) {
      users.remove(userId);
    } else {
      // ก่อนเพิ่มต้องเช็คว่าผู้ใช้มี reaction อื่นอยู่หรือไม่ → ต้องลบ reaction เดิม
      reactions.forEach((key, val) {
        (val as List).remove(userId);
      });
      users.add(userId);
    }

    reactions[emoji] = users;

    await postRef.update({'reactions': reactions});
    loadPosts(); // refresh UI
  } catch (e) {
    print("Reaction error: $e");
  }
}
Future<void> loadPosts() async {
  try {
    emit(PostsLoading());
    final posts = await postRepo.fetchAllPosts(); // ← ชื่ออาจแตกต่าง ให้ดูชื่อใน repo
    emit(PostsLoaded(posts));
  } catch (e) {
    emit(PostsError(e.toString()));
  }
}

Future<void> setReaction(String postId, String userId, String emoji) async {
  if (state is! PostsLoaded) return;
  final posts = (state as PostsLoaded).posts;

  final index = posts.indexWhere((p) => p.id == postId);
  if (index == -1) return;

  final post = posts[index];
  final reactions = Map<String, List<String>>.from(post.reactions);

  // ✅ ดึง reaction เก่าก่อนลบ
  final oldReaction = post.myReaction(userId);

  // ✅ ลบ reaction เดิมออกก่อน
  reactions.forEach((key, list) => list.remove(userId));

  // ✅ ถ้ากด emoji เดิม → ยกเลิก (ไม่ต้องเพิ่มกลับ)
  if (oldReaction == emoji) {
    // คือยกเลิก reaction → ไม่เพิ่มใหม่
  } else {
    // ✅ เพิ่ม reaction ใหม่
    reactions.putIfAbsent(emoji, () => []);
    reactions[emoji]!.add(userId);
  }

  // ✅ อัปเดต UI ทันที
  final updatedPost = post.copyWith(reactions: reactions);
  final updatedPosts = [...posts]..[index] = updatedPost;
  emit(PostsLoaded(updatedPosts));

  // ✅ อัปเดต Firestore
  FirebaseFirestore.instance.collection('posts').doc(postId).update({
    'reactions': reactions,
  });
}
}