import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../data/firebase_page_repo.dart';
import '../../domain/entities/page_model.dart';

class PageCommentsPage extends StatefulWidget {
  final String pageId;
  final String postId;

  const PageCommentsPage({
    super.key,
    required this.pageId,
    required this.postId,
  });

  @override
  State<PageCommentsPage> createState() => _PageCommentsPageState();
}

class _PageCommentsPageState extends State<PageCommentsPage> {
  final _repo = FirebasePageRepo();
  final _ctrl = TextEditingController();

  String get myUid => FirebaseAuth.instance.currentUser!.uid;
  String? pageOwnerId;

  @override
  void initState() {
    super.initState();
    _loadPageOwner();
  }

  Future<void> _loadPageOwner() async {
    final doc = await FirebaseFirestore.instance.collection('pages').doc(widget.pageId).get();
    setState(() {
      pageOwnerId = doc.data()?['ownerId'];
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _ctrl.text.trim();
    if (t.isEmpty) return;

    try {
      await _repo.addComment(
        pageId: widget.pageId,
        postId: widget.postId,
        userId: myUid,
        text: t,
      );
      _ctrl.clear();
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ส่งคอมเมนต์ไม่สำเร็จ: $e')),
      );
    }
  }

  Future<void> _deleteComment(String commentId) async {
    await FirebaseFirestore.instance
        .collection('pages')
        .doc(widget.pageId)
        .collection('posts')
        .doc(widget.postId)
        .collection('comments')
        .doc(commentId)
        .delete();
  }

  String _fmt(DateTime? dt) {
    if (dt == null) return '';
    final d = dt.toLocal();
    return "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} "
        "${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Comments')),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<PageComment>>(
              stream: _repo.streamComments(
                pageId: widget.pageId,
                postId: widget.postId,
              ),
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snap.hasError) {
                  return Center(child: Text('เกิดข้อผิดพลาด: ${snap.error}'));
                }

                final comments = snap.data ?? [];
                if (comments.isEmpty) {
                  return const Center(child: Text('ยังไม่มีคอมเมนต์'));
                }

                return ListView.separated(
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: comments.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final c = comments[i];

                    final canDelete = (c.userId == myUid) || (pageOwnerId == myUid);

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundImage: (c.userProfileImage.isNotEmpty)
                            ? NetworkImage(c.userProfileImage)
                            : null,
                        child: (c.userProfileImage.isEmpty)
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      title: Text(
                        c.userName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.text),
                          Text(
                            _fmt(c.createdAt),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                          ),
                        ],
                      ),
                      trailing: canDelete
                          ? PopupMenuButton(
                              onSelected: (v) {
                                if (v == 'delete') _deleteComment(c.id);
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'delete', child: Text('ลบคอมเมนต์')),
                              ],
                            )
                          : null,
                    );
                  },
                );
              },
            ),
          ),

          // พิมพ์คอมเมนต์
          SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      decoration: const InputDecoration(
                        hintText: 'พิมพ์คอมเมนต์…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: _send,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
