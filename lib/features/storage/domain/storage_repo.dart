import 'dart:typed_data';

abstract class StorageRepo {
  // ---------- PROFILE ----------
  Future<String?> uploadProfileImageMobile(String path, String fileName);
  Future<String?> uploadProfileImageWeb(Uint8List fileBytes, String fileName);

  // ---------- POST (IMAGE) ----------
  Future<String?> uploadPostImageMobile(String path, String fileName);
  Future<String?> uploadPostImageWeb(Uint8List fileBytes, String fileName);

  // ---------- POST (VIDEO) ----------
  Future<String?> uploadPostVideoMobile(String path, String fileName);
  Future<String?> uploadPostVideoWeb(Uint8List fileBytes, String postId, {String? fileName});
  // (ออปชัน) สำหรับ thumbnail ของวิดีโอ (ยังไม่บังคับ)
  Future<String?> getVideoThumbnail(String videoUrl) async => null;
}
