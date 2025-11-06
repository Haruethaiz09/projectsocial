import 'dart:typed_data';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:projectsocial/features/profile/domain/entities/profile_user.dart';
import 'package:projectsocial/features/profile/domain/repos/profile_repo.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_states.dart';
import 'package:projectsocial/features/storage/domain/storage_repo.dart';

class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepo profileRepo;
  final StorageRepo storageRepo;

  ProfileCubit({
    required this.profileRepo,
    required this.storageRepo,
  }) : super(ProfileInitial());

  // ------- Read profile -------
  Future<void> fetchUserProfile(String uid) async {
    try {
      emit(ProfileLoading());
      final user = await profileRepo.fetchUserProfile(uid);
      if (user != null) {
        emit(ProfileLoaded(user));
      } else {
        emit(ProfileError('User not found'));
      }
    } catch (e) {
      emit(ProfileError(e.toString()));
    }
  }

  Future<ProfileUser?> getUserProfile(String uid) async {
    return await profileRepo.fetchUserProfile(uid);
  }

  // ------- Update profile (bio + image) -------
  Future<void> updateProfile({
    required String uid,
    String? newBio,
    Uint8List? imageWebBytes,
    String? imageMobilePath,
    bool? newIsPrivate,
  }) async {
    emit(ProfileLoading());
    try {
      final currentUser = await profileRepo.fetchUserProfile(uid);
      if (currentUser == null) {
        emit(ProfileError('Failed to fetch user for profile update'));
        return;
      }

      String? imageDownloadUrl;
      if (imageWebBytes != null || imageMobilePath != null) {
        if (imageMobilePath != null) {
          imageDownloadUrl =
              await storageRepo.uploadProfileImageMobile(imageMobilePath, uid);
        } else if (imageWebBytes != null) {
          imageDownloadUrl =
              await storageRepo.uploadProfileImageWeb(imageWebBytes, uid);
        }
        if (imageDownloadUrl == null) {
          emit(ProfileError('Failed to upload image'));
          return;
        }
      }

      final updated = currentUser.copyWith(
        newBio: newBio ?? currentUser.bio,
        newProfileImageUrl: imageDownloadUrl ?? currentUser.profileImageUrl,
        newIsPrivate: newIsPrivate ?? currentUser.isPrivate,
      );

      await profileRepo.updateProfile(updated);
      await fetchUserProfile(uid); // refresh
    } catch (e) {
      emit(ProfileError('Error updating profile: $e'));
    }
  }

  // ------- Follow / Unfollow -------
  Future<void> toggleFollow(String currentUserId, String targetUserId) async {
  try {
    // ทำงานตามกติกาใน repo (ถ้า private และยังไม่ตาม -> จะสร้างคำขอ)
    await profileRepo.toggleFollow(currentUserId, targetUserId);

    //  สำคัญ: รีเฟรช "โปรไฟล์ของเป้าหมาย" เสมอ
    final target = await profileRepo.fetchUserProfile(targetUserId);
    if (target != null) {
      emit(ProfileLoaded(target));
    } else {
      emit(ProfileError("Target profile not found"));
    }
  } catch (e) {
    emit(ProfileError("Error toggling follow status: $e"));
  }
}

  // ------- Respond follow request (accept/decline) -------
  Future<void> respondFollowRequest({
    required String requesterUid,
    required bool accept,
  }) async {
    try {
      emit(ProfileLoading());

      final ownerUid = FirebaseAuth.instance.currentUser!.uid;

      await profileRepo.respondRequest(
        ownerUid: ownerUid,
        requesterUid: requesterUid,
        accept: accept,
      );

      final refreshed = await profileRepo.fetchUserProfile(ownerUid);
      if (refreshed != null) {
        emit(ProfileLoaded(refreshed));
      } else {
        emit(ProfileError('ไม่สามารถรีเฟรชโปรไฟล์ได้'));
      }
    } catch (e) {
      emit(ProfileError(e.toString()));
    }
  }

  // ส่งคำขอติดตาม (เมื่อโปรไฟล์เป็น private)
  Future<void> requestFollow(String currentUid, String targetUid) async {
  try {
    emit(ProfileLoading());
    await profileRepo.requestFollow(currentUid, targetUid);
    final updated = await profileRepo.fetchUserProfile(targetUid);
    if (updated != null) emit(ProfileLoaded(updated));
  } catch (e) {
    emit(ProfileError("Error sending follow request: $e"));
  }
}

  // ยกเลิกคำขอติดตาม (ก่อนที่อีกฝั่งจะตอบ)
  Future<void> cancelFollowRequest(String currentUid, String targetUid) async {
  try {
    emit(ProfileLoading());
    await profileRepo.cancelFollowRequest(currentUid, targetUid);
    final updated = await profileRepo.fetchUserProfile(targetUid);
    if (updated != null) emit(ProfileLoaded(updated));
  } catch (e) {
    emit(ProfileError("Error canceling follow request: $e"));
  }
}

}
