import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:projectsocial/features/storage/domain/storage_repo.dart';
import 'package:mime/mime.dart';

class FirebaseStorageRepo implements StorageRepo {
  final FirebaseStorage storage = FirebaseStorage.instance;

  /*
  ===========================================
  PROFILE IMAGES
  ===========================================
  */

  @override
  Future<String?> uploadProfileImageMobile(String path, String fileName) {
    return _uploadFile(path, fileName, "profile_images");
  }

  @override
  Future<String?> uploadProfileImageWeb(Uint8List fileBytes, String fileName) {
    return _uploadFileBytes(fileBytes, fileName, "profile_images");
  }

  /*
  ===========================================
  POST IMAGES
  ===========================================
  */

  @override
  Future<String?> uploadPostImageMobile(String path, String fileName) {
    return _uploadFile(path, fileName, "posts/images");
  }

  @override
  Future<String?> uploadPostImageWeb(Uint8List fileBytes, String fileName) {
    return _uploadFileBytes(fileBytes, fileName, "posts/images");
  }

  /*
  ===========================================
  POST VIDEOS
  ===========================================
  */

  @override
  Future<String?> uploadPostVideoMobile(String path, String fileName) {
    return _uploadFile(path, fileName, "posts/videos");
  }

  @override
Future<String?> uploadPostVideoWeb(
  Uint8List fileBytes,
  String postId, {
  String? fileName,
}) {
  final name = fileName ?? 'video_$postId.mp4';
  return _uploadFileBytes(fileBytes, name, "posts/videos");
}

  /*
  ===========================================
  (OPTIONAL) GET VIDEO THUMBNAIL
  ===========================================
  */
  @override
  Future<String?> getVideoThumbnail(String videoUrl) async {
    // ยังไม่สร้าง thumbnail จริง
    // ถ้ามีภายหลังสามารถใช้ video_thumbnail package ได้
    return null;
  }

  /*
  ===========================================
  HELPER METHODS
  ===========================================
  */

  // Mobile platforms (File)
  Future<String?> _uploadFile(String path, String fileName, String folder) async {
  try {
    final file = File(path);

    // เดา MIME จาก path
    final contentType = lookupMimeType(file.path) ?? 'application/octet-stream';

    final storageRef = storage.ref().child('$folder/$fileName');

    final uploadTask = await storageRef.putFile(
      file,
      SettableMetadata(contentType: contentType),
    );

    final downloadUrl = await uploadTask.ref.getDownloadURL();
    return downloadUrl;
  } catch (e) {
    print("❌ Upload file error: $e");
    return null;
  }
}

Future<String?> _uploadFileBytes(
  Uint8List fileBytes, String fileName, String folder) async {
  try {
    // เดา MIME จากชื่อไฟล์/bytes
    final contentType = lookupMimeType(fileName, headerBytes: fileBytes)
        ?? 'application/octet-stream';

    final storageRef = storage.ref().child('$folder/$fileName');

    final uploadTask = await storageRef.putData(
      fileBytes,
      SettableMetadata(contentType: contentType),
    );

    final downloadUrl = await uploadTask.ref.getDownloadURL();
    return downloadUrl;
  } catch (e) {
    print("❌ Upload fileBytes error: $e");
    return null;
  }
}
}
