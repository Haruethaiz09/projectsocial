// lib/features/chat/presentation/pages/chat_page.dart
import 'dart:io';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

class ChatPage extends StatefulWidget {
  final String conversationId;
  final String peerUid;
  final String? peerName; // optional

  const ChatPage({
    super.key,
    required this.conversationId,
    required this.peerUid,
    this.peerName,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ctrl = TextEditingController();
  final db = FirebaseFirestore.instance;
  final _picker = ImagePicker();

  String get myUid => FirebaseAuth.instance.currentUser!.uid;

  String? _peerName;
  bool _loadingName = false;

  @override
  void initState() {
    super.initState();
    _initPeerName();
  }

  Future<void> _initPeerName() async {
    if (widget.peerName != null && widget.peerName!.trim().isNotEmpty) {
      _peerName = widget.peerName;
      setState(() {});
      return;
    }
    try {
      setState(() => _loadingName = true);
      final snap = await db.collection('users').doc(widget.peerUid).get();
      if (snap.exists) {
        final data = snap.data() ?? const {};
        _peerName = data['name'] ?? data['displayName'] ?? 'User';
      } else {
        _peerName = 'User';
      }
    } catch (_) {
      _peerName = 'User';
    } finally {
      if (mounted) setState(() => _loadingName = false);
    }
  }

  // ---------- ส่งข้อความตัวอักษร ----------
  Future<void> _send() async {
    final text = ctrl.text.trim();
    if (text.isEmpty) return;
    ctrl.clear();

    final msgRef = db
        .collection('conversations')
        .doc(widget.conversationId)
        .collection('messages')
        .doc();

    await msgRef.set({
      'id': msgRef.id,
      'senderId': myUid,
      'type': 'text',
      'text': text,
      'imageUrl': '',
      'mediaUrl': '',
      'thumbnailUrl': '',
      'durationMs': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await db.collection('conversations').doc(widget.conversationId).set({
      'lastMessage': text,
      'lastSenderId': myUid,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // ---------- ส่งรูปภาพ ----------
  Future<void> _pickAndSendImage() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (picked == null) return;

      final file = File(picked.path); // Android/iOS

      final storageRef = FirebaseStorage.instance
          .ref()
          .child(
            'conversations/${widget.conversationId}/images/'
            '${DateTime.now().millisecondsSinceEpoch}_${picked.name}',
          );

      final snapshot = await storageRef.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await snapshot.ref.getDownloadURL();

      final msgRef = db
          .collection('conversations')
          .doc(widget.conversationId)
          .collection('messages')
          .doc();

      await msgRef.set({
        'id': msgRef.id,
        'senderId': myUid,
        'type': 'image',
        'text': '',
        'imageUrl': url, // legacy field
        'mediaUrl': url,  // unified field
        'thumbnailUrl': '',
        'durationMs': 0,
        'createdAt': FieldValue.serverTimestamp(),
      });

      await db.collection('conversations').doc(widget.conversationId).set({
        'lastMessage': '[image]',
        'lastSenderId': myUid,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ส่งรูปไม่สำเร็จ: $e')),
      );
    }
  }

  // ---------- ส่งวิดีโอ ----------
  Future<void> _pickAndSendVideo() async {
    try {
      final picked = await _picker.pickVideo(source: ImageSource.gallery);
      if (picked == null) return;

      final file = File(picked.path);
      final ts = DateTime.now().millisecondsSinceEpoch;

      // 1) สร้าง thumbnail เป็น bytes
      Uint8List? thumbBytes;
      try {
        thumbBytes = await VideoThumbnail.thumbnailData(
          video: picked.path,
          imageFormat: ImageFormat.JPEG,
          maxWidth: 512,
          quality: 70,
        );
      } catch (_) {}

      // 2) หา duration
      int durationMs = 0;
      try {
        final v = VideoPlayerController.file(file);
        await v.initialize();
        durationMs = v.value.duration.inMilliseconds;
        await v.dispose();
      } catch (_) {}

      // 3) อัปโหลดไฟล์ขึ้น Storage
      final storage = FirebaseStorage.instance;
      final videoRef = storage.ref(
        'conversations/${widget.conversationId}/videos/$ts-${picked.name}.mp4',
      );
      final videoSnap = await videoRef.putFile(
        file,
        SettableMetadata(contentType: 'video/mp4'),
      );
      final videoUrl = await videoSnap.ref.getDownloadURL();

      String thumbUrl = '';
      if (thumbBytes != null) {
        final thumbRef =
            storage.ref('conversations/${widget.conversationId}/thumbs/$ts.jpg');
        final thumbSnap = await thumbRef.putData(
          thumbBytes,
          SettableMetadata(contentType: 'image/jpeg'),
        );
        thumbUrl = await thumbSnap.ref.getDownloadURL();
      }

      // 4) บันทึก message type = video
      final msgRef = db
          .collection('conversations')
          .doc(widget.conversationId)
          .collection('messages')
          .doc();

      await msgRef.set({
        'id': msgRef.id,
        'senderId': myUid,
        'type': 'video',
        'text': '',
        'imageUrl': '',       // legacy
        'mediaUrl': videoUrl, // video url
        'thumbnailUrl': thumbUrl,
        'durationMs': durationMs,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 5) อัปเดตหัวข้อห้อง
      await db.collection('conversations').doc(widget.conversationId).set({
        'lastMessage': '[video]',
        'lastSenderId': myUid,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ส่งวิดีโอไม่สำเร็จ: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final msgs = db
        .collection('conversations')
        .doc(widget.conversationId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: Text(_loadingName ? 'Chat…' : (_peerName ?? 'User')),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: msgs,
              builder: (_, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snap.hasData || snap.data!.docs.isEmpty) {
                  return const Center(child: Text('เริ่มบทสนทนา'));
                }

                final docs = snap.data!.docs;
                return ListView.builder(
                  reverse: true,
                  itemCount: docs.length,
                  itemBuilder: (_, i) {
                    final m = docs[i].data() as Map<String, dynamic>;
                    final isMe = m['senderId'] == myUid;

                    final type = (m['type'] ?? '').toString();
                    final text = (m['text'] ?? '').toString();
                    final imageUrl = (m['imageUrl'] ?? '').toString();
                    final mediaUrl = (m['mediaUrl'] ?? '').toString();
                    final thumbnailUrl = (m['thumbnailUrl'] ?? '').toString();
                    final durationMs =
                        (m['durationMs'] is int) ? m['durationMs'] as int : 0;

                    return MessageBubble(
                      isMe: isMe,
                      type: type,
                      text: text,
                      imageUrl: imageUrl,
                      mediaUrl: mediaUrl,
                      thumbnailUrl: thumbnailUrl,
                      durationMs: durationMs,
                    );
                  },
                );
              },
            ),
          ),

          // ===== แถบพิมพ์ + ปุ่มแนบรูป/วิดีโอ =====
          SafeArea(
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.photo),
                  onPressed: _pickAndSendImage,
                  tooltip: 'แนบรูป',
                ),
                IconButton(
                  icon: const Icon(Icons.videocam),
                  onPressed: _pickAndSendVideo,
                  tooltip: 'แนบวิดีโอ',
                ),
                Expanded(
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: TextField(
                      controller: ctrl,
                      decoration: const InputDecoration(
                        hintText: 'Message…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                ),
                IconButton(icon: const Icon(Icons.send), onPressed: _send),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// ====== กรอบข้อความรวมทุกชนิด (ข้อความ/รูป/วิดีโอ) ======
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.isMe,
    required this.type,
    required this.text,
    required this.imageUrl,
    required this.mediaUrl,
    required this.thumbnailUrl,
    required this.durationMs,
  });

  final bool isMe;
  final String type;
  final String text;
  final String imageUrl;
  final String mediaUrl;
  final String thumbnailUrl;
  final int durationMs;

  @override
  Widget build(BuildContext context) {
    // สีพื้นฝั่งเรา/คู่สนทนา
    final bubbleBgMe   = Theme.of(context).colorScheme.secondaryContainer;
    final bubbleBgPeer = Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.9);

    // มุมโค้ง
    final borderRadius = BorderRadius.only(
      topLeft: const Radius.circular(12),
      topRight: const Radius.circular(12),
      bottomLeft: Radius.circular(isMe ? 12 : 2),
      bottomRight: Radius.circular(isMe ? 2 : 12),
    );

    // ตรวจว่าข้อความนี้เป็น "สื่อ" (รูปหรือวิดีโอ)
    final isMedia = (type == 'image' || type == 'video' || imageUrl.isNotEmpty);

    // เนื้อในของบับเบิล
    Widget inner;
    if (type == 'video' || (mediaUrl.isNotEmpty && imageUrl.isEmpty)) {
      inner = _VideoBubble(
        videoUrl: mediaUrl,
        thumbnailUrl: thumbnailUrl,
        durationMs: durationMs,
      );
    } else if (type == 'image' || imageUrl.isNotEmpty) {
      final url = imageUrl.isNotEmpty ? imageUrl : mediaUrl;
      inner = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: CachedNetworkImage(
          imageUrl: url,
          width: 220,
          fit: BoxFit.cover,
          placeholder: (_, __) => Container(
            width: 220,
            height: 160,
            alignment: Alignment.center,
            child: const CircularProgressIndicator(strokeWidth: 2),
          ),
          errorWidget: (_, __, ___) => Container(
            width: 220,
            height: 160,
            color: Colors.black12,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image),
          ),
        ),
      );
    } else {
      // ข้อความธรรมดา —> จะมีกรอบ
      inner = Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }

    // ใช้เส้นขอบเฉพาะข้อความเท่านั้น
    final bubble = Container(
      padding: isMedia
          ? const EdgeInsets.all(6)
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isMe ? bubbleBgMe : bubbleBgPeer,
        borderRadius: borderRadius,
        border: isMedia
            ? null // ❌ รูป/วิดีโอ ไม่ต้องมีกรอบ
            : Border.all(color: Colors.black26, width: 1), // ✅ ข้อความมีกรอบ
      ),
      child: inner,
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        if (!isMe) ...[
          const SizedBox(width: 8),
          const CircleAvatar(
            radius: 12,
            child: Icon(Icons.person, size: 14),
          ),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: bubble,
          ),
        ),
        if (isMe) const SizedBox(width: 8),
      ],
    );
  }
}

/// ===== Widget แสดงวิดีโอในบับเบิล + เพจเล่นวิดีโอ =====
class _VideoBubble extends StatelessWidget {
  final String videoUrl;
  final String thumbnailUrl;
  final int durationMs;

  const _VideoBubble({
    required this.videoUrl,
    required this.thumbnailUrl,
    required this.durationMs,
  });

  String _fmt(int ms) {
    final d = Duration(milliseconds: ms);
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _VideoPlayerPage(url: videoUrl)),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 220,
            height: 140,
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: Colors.black12,
              borderRadius: BorderRadius.circular(10),
            ),
            child: (thumbnailUrl.isNotEmpty)
                ? CachedNetworkImage(imageUrl: thumbnailUrl, fit: BoxFit.cover)
                : const Icon(Icons.videocam, size: 48),
          ),
          const Icon(Icons.play_circle_fill, size: 56, color: Colors.white),
          Positioned(
            right: 8,
            bottom: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                _fmt(durationMs),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoPlayerPage extends StatefulWidget {
  final String url;
  const _VideoPlayerPage({required this.url});

  @override
  State<_VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<_VideoPlayerPage> {
  VideoPlayerController? _v;
  ChewieController? _c;

  @override
  void initState() {
    super.initState();
    _v = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _v!.initialize().then((_) {
      _c = ChewieController(
        videoPlayerController: _v!,
        autoPlay: true,
        looping: false,
        allowMuting: true,
        allowPlaybackSpeedChanging: true,
      );
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    _v?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Video')),
      body: Center(
        child: (_c != null)
            ? Chewie(controller: _c!)
            : const CircularProgressIndicator(),
      ),
    );
  }
}
