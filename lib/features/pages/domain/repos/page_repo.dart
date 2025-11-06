import 'dart:io';
import '../entities/page_model.dart';

abstract class PageRepo {
  // Pages
  Stream<List<PageModel>> streamAllPages();
  Stream<PageModel?> streamPage(String id);

  Future<String> createPage({
    required String ownerId,
    required String name,
    required String description,
    String? coverImageUrl,
  });

  Future<void> toggleFollow({required String pageId, required String userId});
  Future<void> updatePage(PageModel page);

  // Cover
  Future<String> uploadCover(String pageId, File file);

  // Posts
  Future<String> uploadPostImage(String pageId, File file);
  Future<void> createPost({
    required String pageId,
    required String ownerId,
    required String text,
    String? imageUrl,
  });
  Stream<List<PagePost>> streamPosts(String pageId);

  // ✅ Interaction
  Future<void> toggleLike({
    required String pageId,
    required String postId,
    required String userId,
  });

  Future<void> addComment({
    required String pageId,
    required String postId,
    required String userId,
    required String text,
  });

  Stream<List<PageComment>> streamComments({
    required String pageId,
    required String postId,
  });

  Future<void> deletePost({
    required String pageId,
    required String postId,
    String? imageUrl,
  });

Future<void> deletePage(String pageId);
}
