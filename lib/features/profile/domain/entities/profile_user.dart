import 'package:projectsocial/features/auth/domain/entities/app_user.dart';

class ProfileUser extends AppUser {
  final String bio;
  final String profileImageUrl;
  final List<String> followers;
  final List<String> following;
  final bool isPrivate;
  final List<String> followRequests;

  ProfileUser({
    required super.uid,
    required super.email,
    required super.name,
    required this.bio,
    required this.profileImageUrl,
    required this.followers,
    required this.following,
    this.isPrivate = false,
    this.followRequests = const [],
  });

  //  copyWith ที่รองรับฟิลด์ใหม่ด้วย
  ProfileUser copyWith({
    String? newBio,
    String? newProfileImageUrl,
    List<String>? newFollowers,
    List<String>? newFollowing,
    bool? newIsPrivate,
    List<String>? newFollowRequests,
  }) {
    return ProfileUser(
      uid: uid,
      email: email,
      name: name,
      bio: newBio ?? bio,
      profileImageUrl: newProfileImageUrl ?? profileImageUrl,
      followers: newFollowers ?? followers,
      following: newFollowing ?? following,
      isPrivate: newIsPrivate ?? isPrivate,
      followRequests: newFollowRequests ?? followRequests,
    );
  }

  //  convert ProfileUser -> JSON (Firestore document)
  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'email': email,
      'name': name,
      'bio': bio,
      'profileImageUrl': profileImageUrl,
      'followers': followers,
      'following': following,
      'isPrivate': isPrivate,
      'followRequests': followRequests,
    };
  }

  //  convert JSON -> ProfileUser
  factory ProfileUser.fromJson(Map<String, dynamic> json) {
    return ProfileUser(
      uid: json['uid'],
      email: json['email'],
      name: json['name'],
      bio: json['bio'] ?? '',
      profileImageUrl: json['profileImageUrl'] ?? '',
      followers: List<String>.from(json['followers'] ?? []),
      following: List<String>.from(json['following'] ?? []),
      isPrivate: json['isPrivate'] ?? false,
      followRequests: List<String>.from(json['followRequests'] ?? const []),
    );
  }
}
