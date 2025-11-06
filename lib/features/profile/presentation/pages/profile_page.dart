import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:projectsocial/features/auth/domain/entities/app_user.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:projectsocial/features/post/presentation/components/post_tile.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_cubit.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_states.dart';
import 'package:projectsocial/features/profile/presentation/components/bio_box.dart';
import 'package:projectsocial/features/profile/presentation/components/follow_button.dart';
import 'package:projectsocial/features/profile/presentation/components/profile_stats.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_cubit.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_states.dart';
import 'package:projectsocial/features/profile/presentation/pages/follower_page.dart';
import 'edit_profile_page.dart';
import 'package:projectsocial/features/chat/presentation/pages/chat_page.dart';
import 'follow_requests_page.dart';
import 'package:projectsocial/features/profile/domain/entities/profile_user.dart';

class ProfilePage extends StatefulWidget {
  final String uid;
  const ProfilePage({super.key, required this.uid});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late AuthCubit authCubit;
  late ProfileCubit profileCubit;

  AppUser? currentUser;
  int postCount = 0;

  @override
  void initState() {
    super.initState();
    authCubit = context.read<AuthCubit>();
    profileCubit = context.read<ProfileCubit>();
    currentUser = authCubit.currentUser;
    profileCubit.fetchUserProfile(widget.uid);
  }

  // =============== Chat ===============
  Future<void> _startChat(String meUid, String otherUid, String otherName) async {
    if (meUid.isEmpty || otherUid.isEmpty) return;
    try {
      final db = FirebaseFirestore.instance;
      final ids = [meUid, otherUid]..sort();
      final conversationId = '${ids[0]}_${ids[1]}';
      final myName = currentUser?.name ?? '';

      await db.collection('conversations').doc(conversationId).set({
        'members': ids,
        'names': {meUid: myName, otherUid: otherName},
        'lastMessage': '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatPage(
            conversationId: conversationId,
            peerUid: otherUid,
            peerName: otherName,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('เริ่มแชทไม่สำเร็จ: $e')),
      );
    }
  }

  // =============== Follow UI ===============
  Widget _buildFollowArea({
    required bool isOwnProfile,
    required bool isPrivate,
    required bool isFollowing,
    required bool isRequested,
    required String ownerUid,
    required String ownerName,
  }) {
    if (isOwnProfile || currentUser == null) return const SizedBox.shrink();
    final me = currentUser!.uid;

    if (isPrivate) {
      if (isFollowing) {
        return FollowButton(
          isFollowing: true,
          onPressed: () => profileCubit.toggleFollow(me, ownerUid),
        );
      }

      if (isRequested) {
        return SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.hourglass_top),
            label: const Text('Requested — Cancel'),
            onPressed: () async {
              await profileCubit.cancelFollowRequest(me, ownerUid);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('ยกเลิกคำขอติดตามแล้ว')),
                );
              }
            },
          ),
        );
      }

      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          icon: const Icon(Icons.lock),
          label: const Text('Request to follow'),
          onPressed: () => profileCubit.requestFollow(me, ownerUid),
        ),
      );
    } else {
      return FollowButton(
        isFollowing: isFollowing,
        onPressed: () => profileCubit.toggleFollow(me, ownerUid),
      );
    }
  }

  // =============== Posts Zone ===============
  // =============== Posts Zone ===============
Widget _buildPostsZone({
  required bool canSeePosts,
  required String ownerUid,
}) {
  if (!canSeePosts) {
    return _SectionCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(
          children: [
            Icon(Icons.lock,
                size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text('บัญชีนี้เป็นบัญชีส่วนตัว',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            const Text('ติดตามเพื่อดูโพสต์และรูปภาพ'),
          ],
        ),
      ),
    );
  }

  return BlocBuilder<PostCubit, PostState>(builder: (context, pState) {
    if (pState is PostsLoaded) {
      final userPosts = pState.posts.where((p) => p.userId == ownerUid).toList();
      postCount = userPosts.length;

      if (userPosts.isEmpty) {
        return _SectionCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text('No Posts..')),
          ),
        );
      }

      // ✅ แก้ตรงนี้ → ไม่ใช้ _SectionCard อีกต่อไป ให้เหมือน Home 100%
      return ListView.separated(
        itemCount: userPosts.length,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (_, i) {
          final post = userPosts[i];
          return PostTile(
            post: post,
            onDeletePressed: () {
              context.read<PostCubit>().deletePost(post.id);
            },
          );
        },
      );
    } else if (pState is PostsLoading) {
      return _SectionCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else if (pState is PostsError) {
      return _SectionCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Center(child: Text(pState.message)),
        ),
      );
    }
    return const SizedBox.shrink();
  });
}

  // =============== Header (Sliver) ===============
  Widget _header({
    required ProfileUser user,
    required String name,
    required String email,
    required String profileImageUrl,
    required bool isOwnProfile,
    required bool isPrivate,
    required int followerCount,
    required int followingCount,
    required VoidCallback onEditPressed,
    required Widget? requestsButton,
  }) {
    final c = Theme.of(context).colorScheme;
    return SliverAppBar(
      pinned: true,
      expandedHeight: 200,
      backgroundColor: c.surface,
      elevation: 0,
      toolbarHeight: 0,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                c.primary.withOpacity(0.10),
                c.secondary.withOpacity(0.06),
                c.surface,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(56),
                        child: CachedNetworkImage(
                          imageUrl: profileImageUrl,
                          width: 72,
                          height: 72,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => const SizedBox(
                            width: 72,
                            height: 72,
                            child: Center(
                              child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(strokeWidth: 2)),
                            ),
                          ),
                          errorWidget: (_, __, ___) => Container(
                            width: 72,
                            height: 72,
                            color: c.surfaceVariant,
                            alignment: Alignment.center,
                            child: Icon(Icons.person, color: c.primary, size: 34),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                if (isPrivate)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: c.surfaceVariant,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.lock,
                                            size: 14, color: c.onSurfaceVariant),
                                        const SizedBox(width: 4),
                                        Text('Private',
                                            style: TextStyle(
                                              color: c.onSurfaceVariant,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            )),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(email, style: TextStyle(color: c.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          if (requestsButton != null) requestsButton,
                          if (isOwnProfile)
                            IconButton(
                              tooltip: 'Settings',
                              icon: const Icon(Icons.settings),
                              onPressed: onEditPressed,
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ProfileStats(
  postCount: postCount,
  followerCount: followerCount,
  followingCount: followingCount,
  onFollowersTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FollowerPage(
          followers: List<String>.from(user.followers),
          following: List<String>.from(user.following),
        ),
      ),
    );
  },
  onFollowingTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FollowerPage(
          followers: List<String>.from(user.followers),
          following: List<String>.from(user.following),
        ),
      ),
    );
  },
),
const SizedBox(height: 12),

// ✅ ย้าย Bio มาไว้ที่ Header
Align(
  alignment: Alignment.centerLeft,
  child: BioBox(text: user.bio),
),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isOwnProfile =
        (currentUser != null) && (widget.uid == currentUser!.uid);

    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        if (state is ProfileLoaded) {
          final user = state.profileUser;

          final meUid = currentUser?.uid ?? '';
          final isPrivate = user.isPrivate;
          final isFollowing = user.followers.contains(meUid);
          final isRequested = user.followRequests.contains(meUid);
          final canSeePosts = isOwnProfile || !isPrivate || isFollowing;

          // ปุ่มคำขอติดตามพร้อม badge (เฉพาะ owner + private + มีคำขอ)
          Widget? requestsButton;
          if (isOwnProfile) {
            requestsButton = StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, snap) {
                if (!snap.hasData || !snap.data!.exists) {
                  return const SizedBox.shrink();
                }
                final data = snap.data!.data() as Map<String, dynamic>;
                final isPrivateNow = (data['isPrivate'] ?? false) as bool;
                final requests =
                    List<String>.from(data['followRequests'] ?? const []);

                if (!isPrivateNow || requests.isEmpty) {
                  return const SizedBox.shrink();
                }

                return Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      tooltip: 'คำขอติดตาม',
                      icon: const Icon(Icons.person_add),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const FollowRequestsPage()),
                        );
                      },
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${requests.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          }

          return Scaffold(
            body: NestedScrollView(
              headerSliverBuilder: (_, __) => [
                _header(
                  user: user,
                  name: user.name,
                  email: user.email,
                  profileImageUrl: user.profileImageUrl,
                  isOwnProfile: isOwnProfile,
                  isPrivate: isPrivate,
                  followerCount: user.followers.length,
                  followingCount: user.following.length,
                  onEditPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EditProfilePage(user: user),
                      ),
                    );
                  },
                  requestsButton: requestsButton,
                ),
              ],
              body: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  // Follow / Message
                  if (!isOwnProfile)
                    _SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildFollowArea(
                            isOwnProfile: isOwnProfile,
                            isPrivate: isPrivate,
                            isFollowing: isFollowing,
                            isRequested: isRequested,
                            ownerUid: user.uid,
                            ownerName: user.name,
                          ),
                          if (currentUser != null) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.chat),
                              label: const Text('Message'),
                              onPressed: () => _startChat(
                                  currentUser!.uid, user.uid, user.name),
                            ),
                          ]
                        ],
                      ),
                    ),

                  // Posts
                  _Label('Posts'),
                  _buildPostsZone(
                    canSeePosts: canSeePosts,
                    ownerUid: widget.uid,
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
          );
        }

        if (state is ProfileLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (state is ProfileError) {
          return Scaffold(
            body: Center(child: Text(state.message)),
        );
      }

        return const Scaffold(
          body: Center(child: Text('No profile found..')),
        );
      },
    );
  }
}

// ===== Small UI helpers =====

class _SectionCard extends StatelessWidget {
  final Widget child;
  const _SectionCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: c.surface,
      surfaceTintColor: c.surfaceTint,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
      child: Text(
        text,
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
