import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:projectsocial/features/profile/domain/entities/profile_user.dart';
import 'package:projectsocial/features/profile/domain/repos/profile_repo.dart';

class FirebaseProfileRepo implements ProfileRepo {
  final FirebaseFirestore firebaseFirestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      firebaseFirestore.collection('users');

  @override
  Future<ProfileUser?> fetchUserProfile(String uid) async {
    try {
      final userDoc = await _users.doc(uid).get();
      if (!userDoc.exists) {
        debugPrint('[ProfileRepo] ❌ users/$uid not found');
        return null;
      }
      final data = userDoc.data();
      if (data == null) return null;

      return ProfileUser(
        uid: uid,
        email: (data['email'] ?? '') as String,
        name: (data['name'] ?? '') as String,
        bio: (data['bio'] ?? '') as String,
        profileImageUrl: (data['profileImageUrl'] ?? '').toString(),
        followers: List<String>.from(data['followers'] ?? const []),
        following: List<String>.from(data['following'] ?? const []),
        isPrivate: (data['isPrivate'] ?? false) as bool,                    // ✅
        followRequests: List<String>.from(data['followRequests'] ?? const []), // ✅
      );
    } catch (e) {
      debugPrint('[ProfileRepo] ⚠️ fetchUserProfile($uid) error: $e');
      return null;
    }
  }

  @override
  Future<void> updateProfile(ProfileUser updatedProfile) async {
    try {
      await _users.doc(updatedProfile.uid).set({
        'bio': updatedProfile.bio,
        'profileImageUrl': updatedProfile.profileImageUrl,
        'isPrivate': updatedProfile.isPrivate,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[ProfileRepo]  updateProfile error: $e');
      throw Exception(e);
    }
  }

  @override
Future<void> toggleFollow(String currentUid, String targetUid) async {
  try {
    final currentRef = _users.doc(currentUid);
    final targetRef  = _users.doc(targetUid);

    final currentSnap = await currentRef.get();
    final targetSnap  = await targetRef.get();
    if (!currentSnap.exists || !targetSnap.exists) return;

    final currentData   = currentSnap.data() ?? {};
    final targetData    = targetSnap.data() ?? {};
    final bool isPrivate = (targetData['isPrivate'] ?? false) as bool;

    final List<String> currentFollowing =
        List<String>.from(currentData['following'] ?? const []);
    final List<String> targetFollowers =
        List<String>.from(targetData['followers']  ?? const []);

    final bool iAmFollowing = currentFollowing.contains(targetUid);
    final bool iAmInFollowers = targetFollowers.contains(currentUid);

    if (isPrivate) {
      if (iAmInFollowers && iAmFollowing) {
        // ✅ private แต่เราตามอยู่ → อนุญาตให้ Unfollow
        await currentRef.update({
          'following': FieldValue.arrayRemove([targetUid]),
        });
        await targetRef.update({
          'followers': FieldValue.arrayRemove([currentUid]),
        });
      } else {
        // ✅ private และยังไม่ตาม → ส่งคำขอติดตาม
        await targetRef.update({
          'followRequests': FieldValue.arrayUnion([currentUid]),
        });
      }
      return;
    }

    // ✅ public → toggle ปกติ
    if (iAmFollowing) {
      await currentRef.update({
        'following': FieldValue.arrayRemove([targetUid]),
      });
      await targetRef.update({
        'followers': FieldValue.arrayRemove([currentUid]),
      });
    } else {
      await currentRef.update({
        'following': FieldValue.arrayUnion([targetUid]),
      });
      await targetRef.update({
        'followers': FieldValue.arrayUnion([currentUid]),
      });
    }
  } catch (e) {
    debugPrint('[ProfileRepo] ⚠️ toggleFollow error: $e');
  }
}


  /* ---------- Private profile: privacy & follow-requests ---------- */

  @override
  Future<void> setPrivacy({required String uid, required bool isPrivate}) async {
    await _users.doc(uid).set({'isPrivate': isPrivate}, SetOptions(merge: true));
  }

  @override
  Future<void> sendFollowRequest({
    required String ownerUid,
    required String requesterUid,
  }) async {
    // ป้องกันซ้ำ
    await _users.doc(ownerUid).update({
      'followRequests': FieldValue.arrayUnion([requesterUid]),
    });
  }

  @override
  Future<void> respondRequest({
    required String ownerUid,
    required String requesterUid,
    required bool accept,
  }) async {
    await firebaseFirestore.runTransaction((tx) async {
      final ownerRef = _users.doc(ownerUid);
      final reqRef = _users.doc(requesterUid);

      // ลบออกจากคิวก่อนเสมอ
      tx.update(ownerRef, {
        'followRequests': FieldValue.arrayRemove([requesterUid]),
      });

      if (!accept) return;

      // อนุมัติ -> เพิ่มความสัมพันธ์ followers/following
      tx.update(ownerRef, {
        'followers': FieldValue.arrayUnion([requesterUid]),
      });
      tx.update(reqRef, {
        'following': FieldValue.arrayUnion([ownerUid]),
      });
    });
  }

  // เมื่อส่งคำขอติดตาม
Future<void> requestFollow(String currentUid, String targetUid) async {
  final users = firebaseFirestore.collection('users');
  try {
    await users.doc(targetUid).update({
      'followRequests': FieldValue.arrayUnion([currentUid]),
    });
    debugPrint('[ProfileRepo] 📩 $currentUid requested to follow $targetUid');
  } catch (e) {
    debugPrint('[ProfileRepo] ⚠️ requestFollow error: $e');
  }
}

// เมื่อยกเลิกคำขอติดตาม
Future<void> cancelFollowRequest(String currentUid, String targetUid) async {
  final users = firebaseFirestore.collection('users');
  try {
    await users.doc(targetUid).update({
      'followRequests': FieldValue.arrayRemove([currentUid]),
    });
    debugPrint('[ProfileRepo] ❌ $currentUid canceled request to $targetUid');
  } catch (e) {
    debugPrint('[ProfileRepo] ⚠️ cancelFollowRequest error: $e');
  }
}

}
