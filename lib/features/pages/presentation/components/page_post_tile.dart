import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../../pages/data/firebase_page_repo.dart';
import '../../../pages/domain/entities/page_model.dart';
import '../pages/page_comments_page.dart';
import '../../../post/presentation/components/reaction_bar.dart';


class PagePostTile extends StatelessWidget {
  final String pageId;
  final PagePost post;

  PagePostTile({super.key, required this.pageId, required this.post});

  final _db = FirebaseFirestore.instance;
  final _repo = FirebasePageRepo();

  String get myUid => FirebaseAuth.instance.currentUser!.uid;

  CollectionReference<Map<String, dynamic>> get _likesCol =>
      _db.collection('pages').doc(pageId).collection('posts').doc(post.id).collection('likes');

  Future<String> _getPageName() async {
    final doc = await _db.collection('pages').doc(pageId).get();
    return (doc.data()?['name'] ?? 'Page') as String;
  }

  void _openCommentsPage(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PageCommentsPage(pageId: pageId, postId: post.id),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Post?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await _repo.deletePost(pageId: pageId, postId: post.id, imageUrl: post.imageUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeText = post.createdAt != null
        ? timeago.format(post.createdAt!, locale: 'en_short')
        : '';
    final isOwner = post.ownerId == myUid;

    return FutureBuilder<String>(
      future: _getPageName(),
      builder: (context, snap) {
        final pageName = snap.data ?? "Page";

        return Container(
          margin: const EdgeInsets.only(bottom: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.07),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ===== HEADER =====
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    const CircleAvatar(radius: 24, child: Icon(Icons.flag)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        pageName,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.inversePrimary,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    if (isOwner)
                      IconButton(
                        icon: const Icon(Icons.more_vert),
                        onPressed: () => _confirmDelete(context),
                      ),
                  ],
                ),
              ),

              // ===== IMAGE =====
              if (post.imageUrl != null && post.imageUrl!.isNotEmpty)
                CachedNetworkImage(
                  imageUrl: post.imageUrl!,
                  height: 430,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => const SizedBox(
                    height: 430,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  errorWidget: (_, __, ___) => const Icon(Icons.broken_image),
                ),

              // ===== CAPTION =====
              if (post.text.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.inversePrimary, fontSize: 14),
                      children: [
                        TextSpan(
                          text: "$pageName ",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextSpan(text: post.text.trim()),
                      ],
                    ),
                  ),
                ),

              // ===== ACTIONS =====
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
                child: Row(
                  children: [
                    StreamBuilder<DocumentSnapshot>(
  stream: _db.collection('pages').doc(pageId).collection('posts').doc(post.id).snapshots(),
  builder: (context, snap) {
    final data = snap.data?.data() as Map<String, dynamic>? ?? {};
    final reactions = (data['reactions'] as Map? ?? {}).map((k, v) => MapEntry(k.toString(), List<String>.from(v ?? [])));

    String? myReaction;
    reactions.forEach((emoji, users) {
      if (users.contains(myUid)) myReaction = emoji;
    });

    return GestureDetector(
      onTap: () {
        // tap = unlike / remove reaction
        _db.collection('pages').doc(pageId).collection('posts').doc(post.id).update({
          'reactions.$myReaction': FieldValue.arrayRemove([myUid])
        });
      },
      onLongPress: () {
        final overlay = Overlay.of(context);
        late OverlayEntry entry;

        entry = OverlayEntry(
          builder: (_) => Positioned(
            bottom: 120,
            left: 40,
            child: ReactionBar(
              onReact: (emoji) async {
                // remove old reaction
                for (final e in reactions.keys) {
                  await _db.collection('pages').doc(pageId).collection('posts').doc(post.id).update({
                    'reactions.$e': FieldValue.arrayRemove([myUid])
                  });
                }
                // add new reaction
                await _db.collection('pages').doc(pageId).collection('posts').doc(post.id).update({
                  'reactions.$emoji': FieldValue.arrayUnion([myUid])
                });

                entry.remove();
              },
            ),
          ),
        );

        overlay.insert(entry);
      },
      child: Text(
        myReaction ?? "🤍",
        style: const TextStyle(fontSize: 26),
      ),
    );
  },
),
                    const SizedBox(width: 14),
                    GestureDetector(
                      onTap: () => _openCommentsPage(context),
                      child: const Icon(Icons.mode_comment_outlined, size: 26),
                    ),
                    const Spacer(),
                    Text(timeText, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
                  ],
                ),
              ),

              // ===== LIKE COUNT =====
              StreamBuilder<DocumentSnapshot>(
  stream: _db.collection('pages').doc(pageId).collection('posts').doc(post.id).snapshots(),
  builder: (context, snap) {
    final data = snap.data?.data() as Map<String, dynamic>? ?? {};
    final reactions = (data['reactions'] as Map? ?? {}).map((k, v) => MapEntry(k.toString(), List<String>.from(v ?? [])));

    final items = reactions.entries.where((e) => e.value.isNotEmpty).toList();
    if (items.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Wrap(
        spacing: 10,
        children: items.map((e) => Text("${e.key} ${e.value.length}", style: const TextStyle(fontSize: 14))).toList(),
      ),
    );
  },
),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: StreamBuilder(
                  stream: _likesCol.snapshots(),
                  builder: (context, s) {
                    final count = s.data?.docs.length ?? 0;
                    return Text("$count likes",
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14));
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
