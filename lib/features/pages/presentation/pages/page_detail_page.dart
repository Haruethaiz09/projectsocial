// lib/features/pages/presentation/pages/page_detail_page.dart
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../data/firebase_page_repo.dart';
import '../../domain/entities/page_model.dart';
import '../components/page_post_tile.dart';

class PageDetailPage extends StatefulWidget {
  final String pageId;
  const PageDetailPage({super.key, required this.pageId});

  @override
  State<PageDetailPage> createState() => _PageDetailPageState();
}

class _PageDetailPageState extends State<PageDetailPage> {
  final repo = FirebasePageRepo();
  final _picker = ImagePicker();
  final _postCtrl = TextEditingController();

  String get myUid => FirebaseAuth.instance.currentUser!.uid;

  @override
  void dispose() {
    _postCtrl.dispose();
    super.dispose();
  }

  Future<void> _changeCover() async {
    final x = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null) return;
    try {
      await repo.uploadCover(widget.pageId, File(x.path));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('เปลี่ยนรูป cover ไม่สำเร็จ: $e')),
      );
    }
  }

  Future<void> _createPost({String? imageUrl}) async {
    final text = _postCtrl.text.trim();
    if (text.isEmpty && imageUrl == null) return;
    await repo.createPost(
      pageId: widget.pageId,
      ownerId: myUid,
      text: text,
      imageUrl: imageUrl,
    );
    _postCtrl.clear();
  }

  Future<void> _pickAndPostImage() async {
    final x = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null) return;
    try {
      final url = await repo.uploadPostImage(widget.pageId, File(x.path));
      await _createPost(imageUrl: url);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('อัปโหลดรูปไม่สำเร็จ: $e')),
      );
    }
  }

  /// ยืนยันและลบเพจ
  Future<void> _confirmAndDeletePage(PageModel page) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ลบเพจนี้หรือไม่?'),
        content: const Text('เพจนี้รวมถึงโพสต์และคอมเมนต์ทั้งหมดจะถูกลบถาวร ไม่สามารถกู้คืนได้'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('ยกเลิก')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('ลบ')),
        ],
      ),
    );

    if (ok == true) {
      try {
        await repo.deletePage(page.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ลบเพจเรียบร้อยแล้ว')),
        );
        Navigator.pop(context); // กลับไปหน้ารายการเพจ
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ลบเพจไม่สำเร็จ: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<PageModel?>(
      stream: repo.streamPage(widget.pageId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (!snap.hasData || snap.data == null) {
          return const Scaffold(body: Center(child: Text('Page not found')));
        }

        final page = snap.data!;
        final isOwner = page.ownerId == myUid;
        final isFollowing = page.followers.contains(myUid);

        return Scaffold(
          appBar: AppBar(
            title: Text(page.name),
            actions: [
              if (isOwner)
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    if (value == 'edit') {
                      await showDialog(
                        context: context,
                        builder: (_) => _EditPageDialog(
                          pageId: page.id,
                          name: page.name,
                          description: page.description,
                        ),
                      );
                    } else if (value == 'delete') {
                      await _confirmAndDeletePage(page);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('แก้ไขข้อมูลเพจ')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('ลบเพจ', style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
            ],
          ),
          body: ListView(
            children: [
              // Cover
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: page.coverImageUrl.isEmpty
                        ? Container(
                            color: Theme.of(context).colorScheme.surfaceVariant,
                            child: const Center(child: Icon(Icons.image, size: 64)),
                          )
                        : CachedNetworkImage(
                            imageUrl: page.coverImageUrl,
                            fit: BoxFit.cover,
                            placeholder: (_, __) =>
                                const Center(child: CircularProgressIndicator()),
                            errorWidget: (_, __, ___) =>
                                const Center(child: Icon(Icons.broken_image)),
                          ),
                  ),
                  if (isOwner)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.photo),
                        label: const Text('เปลี่ยนรูป'),
                        onPressed: _changeCover,
                      ),
                    ),
                ],
              ),

              // Title & desc & followers
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(page.name, style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(page.description, style: Theme.of(context).textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    Text('ผู้ติดตาม: ${page.followerCount}'),
                    const SizedBox(height: 12),

                    // Follow / Unfollow
                    if (!isOwner)
                      FilledButton(
                        onPressed: () => repo.toggleFollow(pageId: page.id, userId: myUid),
                        child: Text(isFollowing ? 'Unfollow' : 'Follow'),
                      ),
                  ],
                ),
              ),

              const Divider(),

              // Post composer (owner only)
              if (isOwner)
                _Composer(
                  controller: _postCtrl,
                  onSendText: () => _createPost(),
                  onPickImage: _pickAndPostImage,
                ),

              // ✅ Posts feed (ใช้ไทล์ที่มีไลก์/คอมเมนต์)
              StreamBuilder<List<PagePost>>(
                stream: repo.streamPosts(page.id),
                builder: (context, s) {
                  if (!s.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final posts = s.data!;
                  if (posts.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('ยังไม่มีโพสต์')),
                    );
                  }
                  return ListView.builder(
                    itemCount: posts.length,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemBuilder: (_, i) => PagePostTile(pageId: page.id, post: posts[i]),
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSendText;
  final VoidCallback onPickImage;

  const _Composer({
    required this.controller,
    required this.onSendText,
    required this.onPickImage,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            IconButton(onPressed: onPickImage, icon: const Icon(Icons.image)),
            Expanded(
              child: TextField(
                controller: controller,
                decoration: const InputDecoration(
                  hintText: 'เขียนอะไรบางอย่าง…',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onSubmitted: (_) => onSendText(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: onSendText, child: const Text('โพสต์')),
          ],
        ),
      ),
    );
  }
}

class _EditPageDialog extends StatefulWidget {
  final String pageId;
  final String name;
  final String description;
  const _EditPageDialog({
    required this.pageId,
    required this.name,
    required this.description,
  });

  @override
  State<_EditPageDialog> createState() => _EditPageDialogState();
}

class _EditPageDialogState extends State<_EditPageDialog> {
  late final nameCtrl = TextEditingController(text: widget.name);
  late final descCtrl = TextEditingController(text: widget.description);

  @override
  void dispose() {
    nameCtrl.dispose();
    descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('แก้ไขเพจ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'ชื่อเพจ')),
          const SizedBox(height: 8),
          TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'คำอธิบาย')),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('ยกเลิก')),
        FilledButton(
          onPressed: () async {
            await FirebaseFirestore.instance.collection('pages').doc(widget.pageId).update({
              'name': nameCtrl.text.trim(),
              'description': descCtrl.text.trim(),
              'updatedAt': FieldValue.serverTimestamp(),
            });
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('บันทึก'),
        ),
      ],
    );
  }
}
