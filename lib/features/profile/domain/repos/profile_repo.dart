import 'package:projectsocial/features/profile/domain/entities/profile_user.dart';

abstract class ProfileRepo {
  Future<ProfileUser?> fetchUserProfile(String uid);
  Future<void> updateProfile(ProfileUser updatedUser);
  Future<void> toggleFollow(String currentUid, String targetUid);
  Future<void> setPrivacy({required String uid, required bool isPrivate});
  Future<void> requestFollow(String currentUid, String targetUid);
  Future<void> cancelFollowRequest(String currentUid, String targetUid);
  Future<void> sendFollowRequest({
    required String ownerUid,     // เจ้าของโปรไฟล์
    required String requesterUid, // ผู้ที่กดขอติดตาม
  });
  Future<void> respondRequest({
    required String ownerUid,     // เจ้าของโปรไฟล์
    required String requesterUid, // คนที่ส่งคำขอ
    required bool accept,         // true รับ, false ปฏิเสธ
  });
}
