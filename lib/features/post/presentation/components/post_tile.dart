import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';
import 'package:projectsocial/features/auth/domain/entities/app_user.dart';
import 'package:projectsocial/features/auth/presentation/components/my_text_field.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:projectsocial/features/post/domain/entities/comment.dart';
import 'package:projectsocial/features/post/domain/entities/post.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_cubit.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_states.dart';
import 'package:projectsocial/features/profile/domain/entities/profile_user.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_cubit.dart';
import 'package:projectsocial/features/profile/presentation/pages/profile_page.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:projectsocial/features/post/presentation/components/reaction_bar.dart';


const List<String> reactionOptions = ['👍','❤️','😮'];

class PostTile extends StatefulWidget {
  final Post post;
  final void Function()? onDeletePressed;

  const PostTile({
    super.key,
    required this.post,
    this.onDeletePressed,
  });

  @override
  State<PostTile> createState() => _PostTileState();
}

class _PostTileState extends State<PostTile>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  late final postCubit = context.read<PostCubit>();
  late final profileCubit = context.read<ProfileCubit>();

  bool isOwnPost = false;
  AppUser? currentUser;
  ProfileUser? postUser;

  final showAllCommentsNotifier = ValueNotifier(false);
  String? _selectedReason;
  final _scrollController = ScrollController();
  final commentTextController = TextEditingController();

  // สำหรับแก้แคปชัน
  final _editCaptionCtl = TextEditingController();

  VideoPlayerController? _videoCtrl;
  ChewieController? _chewieCtrl;
  bool _videoReady = false;

  // cache canView
  late final Future<bool> _canViewFuture;

  @override
  void initState() {
    super.initState();
    _getCurrentUser();
    _fetchPostUser();
    _canViewFuture = _canViewPost();
  }

  @override
  void didUpdateWidget(covariant PostTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String newType = widget.post.mediaType.toLowerCase();
    final String oldUrl = oldWidget.post.mediaUrl;
    final String newUrl = widget.post.mediaUrl;
    if (newType == 'video' && newUrl != oldUrl) {
      _disposeVideo();
      if (newUrl.isNotEmpty) {
        _ensureVideoController(newUrl);
      }
    }
  }

  @override
  void dispose() {
    commentTextController.dispose();
    _scrollController.dispose();
    showAllCommentsNotifier.dispose();
    _disposeVideo();
    _editCaptionCtl.dispose();
    super.dispose();
  }

  void _disposeVideo() {
    _chewieCtrl?.dispose();
    _videoCtrl?.dispose();
    _chewieCtrl = null;
    _videoCtrl = null;
    _videoReady = false;
  }

  void _getCurrentUser() {
    final authCubit = context.read<AuthCubit>();
    currentUser = authCubit.currentUser;
    if (currentUser?.uid != null) {
      isOwnPost = (widget.post.userId == currentUser!.uid);
    }
  }

  Future<void> _fetchPostUser() async {
    final fetchedUser = await profileCubit.getUserProfile(widget.post.userId);
    if (!mounted) return;
    if (fetchedUser != null) setState(() => postUser = fetchedUser);
  }

  Future<bool> _canViewPost() async {
    try {
      final viewerId =
          currentUser?.uid ?? FirebaseAuth.instance.currentUser?.uid;
      if (viewerId == null) return false;
      final ownerId = widget.post.userId;

      if (ownerId == viewerId) return true;

      final userSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(ownerId)
          .get();

      final data = userSnap.data() ?? {};
      final bool isPrivate = (data['isPrivate'] == true);

      if (!isPrivate) return true;

      final followersDyn =
          (data['followers'] ?? data['approvedFollowers'] ?? []) as List<dynamic>;
      final followers = followersDyn.map((e) => e.toString()).toList();

      if (followers.contains(viewerId)) return true;

      final viewerSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(viewerId)
          .get();
      final vData = viewerSnap.data() ?? {};
      final followingDyn = (vData['following'] ?? []) as List<dynamic>;
      final following = followingDyn.map((e) => e.toString()).toList();

      return following.contains(ownerId);
    } catch (_) {
      return false;
    }
  }

  Future<void> _reportPost(String postId) async {
    if (currentUser == null || _selectedReason == null) return;

    try {
      await postCubit.reportPost(postId, _selectedReason!);
    } catch (e) {
      debugPrint('reportPost via cubit error: $e');
    }

    try {
      final uid = currentUser?.uid ?? FirebaseAuth.instance.currentUser?.uid;

      await FirebaseFirestore.instance.collection('post_reports').add({
        'postId': postId,
        'ownerId': widget.post.userId,
        'reporterId': uid,
        'reason': _selectedReason,
        'createdAt': FieldValue.serverTimestamp(),
        'postUserName': widget.post.userName,
        'mediaType': widget.post.mediaType,
        'mediaUrl': widget.post.mediaUrl,
        'thumbnailUrl': widget.post.thumbnailUrl,
        'text': widget.post.text,
      });

      await FirebaseFirestore.instance
          .collection('posts')
          .doc(postId)
          .collection('reports')
          .add({
        'reporterId': uid,
        'reason': _selectedReason,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report submitted')),
        );
      }
    } catch (e) {
      debugPrint('fallback Firestore write error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Report write failed: $e')),
        );
      }
    }
  }

  void _toggleLikePost() {
    final uid = currentUser?.uid;
    if (uid == null) return;
    postCubit.toggleLikePost(widget.post.id, uid);
  }

  void _openNewCommentBox() {
    if (currentUser == null) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        content: MyTextField(
          controller: commentTextController,
          hintText: "Type a comment",
          obscureText: false,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              _addComment();
              Navigator.of(context).pop();
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _addComment() {
    final uid = currentUser?.uid;
    if (uid == null) return;
    final text = commentTextController.text.trim();
    if (text.isEmpty) return;

    final newComment = Comment(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      postId: widget.post.id,
      userId: uid,
      userName: currentUser?.name ?? 'User',
      text: text,
      timestamp: DateTime.now(),
    );

    postCubit.addComment(widget.post.id, newComment);
    commentTextController.clear();
  }

  void _confirmDeletePost() {
    final onDelete = widget.onDeletePressed;
    if (onDelete == null) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Post?"),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              onDelete();
              Navigator.of(context).pop();
            },
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  Future<void> _ensureVideoController(String url) async {
    if (_videoCtrl != null) return;
    _videoCtrl = VideoPlayerController.networkUrl(Uri.parse(url));
    try {
      await _videoCtrl!.initialize();
    } catch (_) {
      return;
    }

    _chewieCtrl = ChewieController(
      videoPlayerController: _videoCtrl!,
      autoPlay: false,
      looping: false,
      allowMuting: true,
      allowPlaybackSpeedChanging: true,
      showControlsOnInitialize: true,
    );

    if (mounted) setState(() => _videoReady = true);
  }

  Widget _buildPostMedia() {
    final type = widget.post.mediaType.toLowerCase();
    final url = widget.post.mediaUrl;
    final thumb = widget.post.thumbnailUrl;

    if (type == 'image' && url.isNotEmpty) {
      return CachedNetworkImage(
        imageUrl: url,
        height: 430,
        width: double.infinity,
        fit: BoxFit.cover,
        placeholder: (_, __) => const SizedBox(height: 430),
        errorWidget: (_, __, ___) => const Icon(Icons.error),
      );
    }

    if (type == 'video' && url.isNotEmpty) {
      if (_videoCtrl == null) {
        return FutureBuilder(
          future: _ensureVideoController(url),
          builder: (_, __) {
            if (!_videoReady) {
              if ((thumb ?? '').isNotEmpty) {
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    CachedNetworkImage(
                      imageUrl: thumb!,
                      height: 430,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => const SizedBox(height: 430),
                      errorWidget: (_, __, ___) => const Icon(Icons.videocam),
                    ),
                    const Icon(Icons.play_circle_fill,
                        size: 64, color: Colors.white),
                  ],
                );
              }
              return Container(
                height: 430,
                width: double.infinity,
                color: Colors.black12,
                child: const Center(child: CircularProgressIndicator()),
              );
            }
            return const SizedBox.shrink();
          },
        );
      }

      final aspect =
          (_videoCtrl?.value.isInitialized ?? false) ? _videoCtrl!.value.aspectRatio : 16 / 9;

      return AspectRatio(
        aspectRatio: aspect,
        child: _chewieCtrl != null ? Chewie(controller: _chewieCtrl!) : const SizedBox.shrink(),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildCaption() {
  final caption = widget.post.text.trim();
  if (caption.isEmpty) return const SizedBox.shrink();

  return Padding(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
    child: Align(
      alignment: Alignment.centerLeft,
      child: RichText(
        text: TextSpan(
          style: TextStyle(
            color: Theme.of(context).colorScheme.inversePrimary,
            fontSize: 14,
          ),
          children: [
            TextSpan(
              text: widget.post.userName + " ",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            TextSpan(text: caption),
          ],
        ),
      ),
    ),
  );
}
  // ========= Bottom Sheet (ดูคอมเมนต์ทั้งหมด) =========
  void _openAllCommentsSheet(Post latestPost) {
  final localCommentController = TextEditingController(); // ✅ ใช้เฉพาะใน BottomSheet

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (_, controller) {
          return BlocBuilder<PostCubit, PostState>(
            builder: (context, state) {
              Post post = latestPost;
              if (state is PostsLoaded) {
                post = state.posts.firstWhere(
                  (p) => p.id == latestPost.id,
                  orElse: () => latestPost,
                );
              }

              final comments = post.comments;

              return Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black38,
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        const Text("Comments",
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        )
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView.separated(
                      controller: controller,
                      itemCount: comments.length,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (_, i) {
                        final c = comments[i];
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const CircleAvatar(radius: 16, child: Icon(Icons.person)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.userName,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.bold, fontSize: 14)),
                                    const SizedBox(height: 3),
                                    Text(c.text),
                                  ],
                                ),
                              ),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'delete') {
                                  postCubit.deleteComment(post.id, c.id); // ✅ ลบได้เลย
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'delete', child: Text('Delete')),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: localCommentController, // ✅ ใช้เฉพาะใน BottomSheet
                              decoration: InputDecoration(
                                hintText: 'Write a comment…',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () {
                              final txt = localCommentController.text.trim();
                              if (txt.isEmpty) return;

                              final uid = currentUser?.uid;
                              if (uid == null) return;

                              postCubit.addComment(
                                post.id,
                                Comment(
                                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                                  postId: post.id,
                                  userId: uid,
                                  userName: currentUser?.name ?? "User",
                                  text: txt,
                                  timestamp: DateTime.now(),
                                ),
                              );

                              localCommentController.clear(); // ✅ clear
                            },
                            child: CircleAvatar(
                              radius: 22,
                              child: Icon(Icons.send, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      );
    },
  ).whenComplete(() {
    localCommentController.dispose(); // ✅ ปิด controller หลังปิด BottomSheet
  });
}

  // ========= Edit caption =========
  void _showEditPostDialog() {
    _editCaptionCtl.text = widget.post.text;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit caption'),
        content: MyTextField(
          controller: _editCaptionCtl,
          hintText: "Update your caption",
          obscureText: false,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              final newText = _editCaptionCtl.text.trim();
              if (newText.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Caption cannot be empty')),
                );
                return;
              }

              bool updated = false;
              try {
                await context.read<PostCubit>().updatePostCaption(
                      postId: widget.post.id,
                      newText: newText,
                    );
                updated = true;
              } catch (_) {}

              if (!updated) {
                try {
                  await FirebaseFirestore.instance
                      .collection('posts')
                      .doc(widget.post.id)
                      .update({
                    'text': newText,
                    'updatedAt': FieldValue.serverTimestamp(),
                  });
                  updated = true;
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Update failed: $e')),
                    );
                  }
                }
              }

              if (updated && mounted) {
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Post updated')),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final timeText = timeago.format(widget.post.timestamp, locale: 'en_short');

    return FutureBuilder<bool>(
      future: _canViewFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const SizedBox.shrink();
        }
        if (snap.data != true) {
          return const SizedBox.shrink();
        }

        return Container(
  margin: const EdgeInsets.only(bottom: 12),
  decoration: BoxDecoration(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(14),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withOpacity(0.06),
        blurRadius: 12,
        offset: const Offset(0, 4),
      ),
    ],
  ),
  child: Column(
            children: [
              // Header
              GestureDetector(
  onTap: () => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => ProfilePage(uid: widget.post.userId),
    ),
  ),
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10),
    child: Row(
      children: [
        // Avatar Medium (50px)
        if ((postUser?.profileImageUrl ?? '').isNotEmpty)
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: CachedNetworkImage(
              imageUrl: postUser!.profileImageUrl,
              width: 50,
              height: 50,
              fit: BoxFit.cover,
            ),
          )
        else
          const CircleAvatar(radius: 25, child: Icon(Icons.person, size: 24)),

        const SizedBox(width: 12),

        // Username
        Expanded(
          child: Text(
            widget.post.userName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.inversePrimary,
            ),
          ),
        ),

        // Buttons Right
        if (isOwnPost) ...[
          IconButton(
            icon: Icon(Icons.edit, size: 22, color: Theme.of(context).colorScheme.primary),
            onPressed: _showEditPostDialog,
          ),
          IconButton(
            icon: Icon(Icons.delete, size: 22, color: Theme.of(context).colorScheme.primary),
            onPressed: _confirmDeletePost,
          ),
        ] else
          IconButton(
            icon: Icon(Icons.more_horiz, size: 22, color: Theme.of(context).colorScheme.primary),
            onPressed: _showReportDialog,
          ),
      ],
    ),
  ),
),

              // Media
              _buildPostMedia(),

              // Actions + Caption
              // ===== Caption (อยู่บนปุ่ม like/comment เสมอ) =====
_buildCaption(),

// ===== Actions (like/comment/time/likes) =====
PostActionsRow(
  postId: widget.post.id,
  timeText: timeText,
  onToggleLike: _toggleLikePost,
  onOpenCommentBox: _openNewCommentBox,
  currentUserId: currentUser?.uid,
),

              // Snackbars report states
              BlocListener<PostCubit, PostState>(
                listener: (context, state) {
                  if (state is PostReportLoading) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Reporting post...")),
                    );
                  } else if (state is PostReportError) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Error: ${state.message}")),
                    );
                  } else if (state is PostReportSuccess) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Post reported successfully")),
                    );
                  }
                },
                child: const SizedBox.shrink(),
              ),

              // Comments (preview + Show more)
              BlocBuilder<PostCubit, PostState>(
                builder: (context, state) {
                  if (state is PostsLoaded) {
                    final post = state.posts.firstWhere(
                      (p) => p.id == widget.post.id,
                      orElse: () => widget.post,
                    );
                    final comments = post.comments;
                    if (comments.isEmpty) return const SizedBox.shrink();

                    final preview =
                        comments.length > 2 ? comments.sublist(0, 2) : comments;

                    return Column(
                      children: [
                        ListView.builder(
                          controller: _scrollController,
                          itemCount: preview.length,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (_, i) {
                            final c = preview[i];
                            return ListTile(
                              dense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              title: Text(c.userName,
                                  style:
                                      const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(c.text),
                              trailing: isOwnPost
                                  ? PopupMenuButton<String>(
                                      icon: const Icon(Icons.more_horiz),
                                      onSelected: (value) {
                                        if (value == 'delete') {
                                          postCubit.deleteComment(post.id, c.id);
                                        }
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem(
                                            value: 'delete',
                                            child: Text('Delete comment')),
                                      ],
                                    )
                                  : null,
                            );
                          },
                        ),
                        if (comments.length > 2)
                          TextButton(
                            onPressed: () => _openAllCommentsSheet(post),
                            child: const Text('Show more'),
                          ),
                      ],
                    );
                  } else if (state is PostsLoading) {
                    return const Center(child: CircularProgressIndicator());
                  } else if (state is PostsError) {
                    return Center(child: Text(state.message));
                  }
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showReportDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Report Post"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButton<String>(
              value: _selectedReason,
              hint: const Text("Select reason"),
              onChanged: (value) => setState(() => _selectedReason = value),
              items: const [
                'Inappropriate content',
                'Spam',
                'Copyright violation',
                'Hate speech',
                'Other'
              ].map((v) => DropdownMenuItem<String>(value: v, child: Text(v))).toList(),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              if (_selectedReason != null) {
                _reportPost(widget.post.id);
              }
              Navigator.of(context).pop();
            },
            child: const Text("Report"),
          ),
        ],
      ),
    );
  }
}

// ===== helper model สำหรับ BlocSelector =====
class _RowModel {
  final bool liked;
  final int likesCount;
  final int commentsCount;
  final Map<String, int> reactions;
  const _RowModel(this.liked, this.likesCount, this.commentsCount, this.reactions);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _RowModel &&
          liked == other.liked &&
          likesCount == other.likesCount &&
          commentsCount == other.commentsCount;

  @override
  int get hashCode => Object.hash(liked, likesCount, commentsCount);
}

// ===== แถบไอคอน/ตัวเลข =====
class PostActionsRow extends StatelessWidget {
  const PostActionsRow({
    super.key,
    required this.postId,
    required this.timeText,
    required this.onToggleLike,
    required this.onOpenCommentBox,
    required this.currentUserId,
  });

  final String postId;
  final String timeText;
  final VoidCallback onToggleLike;
  final VoidCallback onOpenCommentBox;
  final String? currentUserId;

  @override
  Widget build(BuildContext context) {
    return BlocSelector<PostCubit, PostState, _RowModel?>(
      selector: (state) {
        if (state is! PostsLoaded) return null;
        final idx = state.posts.indexWhere((e) => e.id == postId);
        if (idx < 0) return null;
        final p = state.posts[idx];
        final me = currentUserId;
        final liked = (me != null && p.likes.contains(me));
        final Map<String, int> reactionSummary = {};
p.reactions.forEach((emoji, users) {
  reactionSummary[emoji] = users.length;
});

return _RowModel(liked, p.likes.length, p.comments.length, reactionSummary);
      },
      builder: (context, model) {
  if (model == null) return const SizedBox.shrink();

  return Padding(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            GestureDetector(
  onTap: () {
    onToggleLike(); // กดธรรมดา = ไลค์
  },

  onLongPressStart: (details) {
  final overlay = Overlay.of(context);
  late OverlayEntry entry;

  final tapPosition = details.globalPosition;

  // ✅ ขนาด popup
  const popupWidth = 200.0;
  const popupHeight = 50.0;

  // ✅ ขนาดจอ
  final screenWidth = MediaQuery.of(context).size.width;
  final screenHeight = MediaQuery.of(context).size.height;

  // ✅ คำนวณให้ popup ไม่หลุดขอบซ้าย/ขวา
  double left = tapPosition.dx - (popupWidth / 2);
  left = left.clamp(8.0, screenWidth - popupWidth - 8.0);

  // ✅ วาง popup เหนือจุดกด
  double top = tapPosition.dy - popupHeight - 12;
  top = top.clamp(60.0, screenHeight - popupHeight - 60.0);

  entry = OverlayEntry(
    builder: (_) => Stack(
      children: [
        GestureDetector(
          onTap: () => entry.remove(),
          child: Container(color: Colors.transparent),
        ),
        Positioned(
          left: left,
          top: top,
          child: ReactionBar(
            onReact: (emoji) {
              if (currentUserId != null) {
                context.read<PostCubit>().setReaction(postId, currentUserId!, emoji);
              }
              entry.remove();
            },
          ),
        ),
      ],
    ),
  );

  overlay.insert(entry);
},

  child: Text(
    (() {
      final postsState = context.read<PostCubit>().state;
      if (postsState is PostsLoaded) {
        final post = postsState.posts.firstWhere((e) => e.id == postId);
        final myEmoji = post.myReaction(currentUserId ?? "");
        if (myEmoji != null) return myEmoji;
      }
      return model.liked ? '❤️' : '🤍';
    })(),
    style: const TextStyle(fontSize: 26),
  ),
),

            const SizedBox(width: 14),
            GestureDetector(
              onTap: onOpenCommentBox,
              child: const Icon(Icons.mode_comment_outlined, size: 26),
            ),
            const Spacer(),
            Text(
              timeText,
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
          ],
        ),

        const SizedBox(height: 6),

        // ✅ Likes count
        Text("${model.likesCount} likes"),

        // ✅ Reactions Row
        if (model.reactions.values.any((count) => count > 0))
  Padding(
    padding: const EdgeInsets.only(left: 14, right: 14, top: 4, bottom: 4),
    child: Wrap(
      spacing: 10,
      children: model.reactions.entries
          .where((entry) => entry.value > 0)
          .map((entry) => Text(
                "${entry.key} ${entry.value}",
                style: const TextStyle(fontSize: 14),
              ))
          .toList(),
    ),
  ),
      ],
    ),
  );
}   
 );
  }
}

