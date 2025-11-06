// lib/features/chat/presentation/pages/chat_list_page.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../data/firebase_chat_repo.dart';
import '../../domain/entities/conversation.dart';
import 'chat_page.dart';

class ChatListPage extends StatelessWidget {
  const ChatListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = FirebaseChatRepo();
    final me = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Chats')),
      body: StreamBuilder<List<Conversation>>(
        stream: repo.streamUserConversations(me),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          final convos = snap.data ?? [];
          if (convos.isEmpty) {
            return const Center(child: Text('ยังไม่มีแชท เริ่มคุยจากโปรไฟล์ได้เลย'));
          }

          return ListView.separated(
            itemCount: convos.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final c = convos[i];
              final meUid = me;
              final peerUid = c.participants.firstWhere(
                (p) => p != meUid,
                orElse: () => meUid,
              );
              return _ConversationTile(
                convo: c,
                peerUid: peerUid,
                onTap: (peerName) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatPage(
                        conversationId: c.id,
                        peerUid: peerUid,
                        peerName: (peerName != null && peerName.isNotEmpty)
                            ? peerName
                            : peerUid,
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  final Conversation convo;
  final String peerUid;
  final void Function(String? peerName) onTap;
  const _ConversationTile({
    required this.convo,
    required this.peerUid,
    required this.onTap,
  });

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final isToday = dt.year == now.year && dt.month == now.month && dt.day == now.day;
    if (isToday) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    return '${dt.day}/${dt.month}/${dt.year}';
  }

  /// แปลงข้อความ lastMessage ให้เป็น label สั้น ๆ สำหรับ media
  String _renderLastMessage(String raw) {
    final s = raw.trim().toLowerCase();
    if (s == '[video]' || s == 'video') return '🎬 วิดีโอ';
    if (s == '[image]' || s == 'image') return '🖼️ รูปภาพ';
    if (s == '[sticker]' || s == 'sticker') return '🔖 สติกเกอร์';
    if (s.isEmpty) return 'No messages yet';
    return raw; // ข้อความปกติ
  }

  @override
  Widget build(BuildContext context) {
    // 1) ชื่อจาก names ก่อน
    final nameFromMap = convo.names?[peerUid]?.toString().trim();
    if (nameFromMap != null && nameFromMap.isNotEmpty) {
      return _tile(context, nameFromMap, null);
    }

    // 2) ไม่มีก็อ่าน users/{peerUid}
    final userDoc = FirebaseFirestore.instance.collection('users').doc(peerUid).snapshots();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: userDoc,
      builder: (context, snap) {
        String displayName = peerUid;
        String? photoUrl;
        if (snap.hasData && snap.data?.data() != null) {
          final data = snap.data!.data()!;
          displayName = (data['name'] ?? data['userName'] ?? data['displayName'] ?? data['email'] ?? peerUid)
              .toString()
              .trim();
          photoUrl = (data['profileImageUrl'] as String?)?.trim();
        }
        return _tile(context, displayName, photoUrl);
      },
    );
  }

  Widget _tile(BuildContext context, String displayName, String? photoUrl) {
    final lastMsgRaw = (convo.lastMessage ?? '');
    final lastMsg = _renderLastMessage(lastMsgRaw);
    final timeText = _formatTime(convo.updatedAt);

    IconData? mediaIcon;
    if (lastMsg == '🎬 วิดีโอ') mediaIcon = Icons.videocam;
    if (lastMsg == '🖼️ รูปภาพ') mediaIcon = Icons.image;
    if (lastMsg == '🔖 สติกเกอร์') mediaIcon = Icons.sticky_note_2;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => onTap(displayName),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // Avatar
              CircleAvatar(
                radius: 27,
                backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                    ? NetworkImage(photoUrl)
                    : null,
                child: (photoUrl == null || photoUrl.isEmpty)
                    ? const Icon(Icons.person, size: 28)
                    : null,
              ),
              const SizedBox(width: 12),

              // Text section
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ชื่อคน
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 4),

                    // ข้อความล่าสุด
                    Row(
                      children: [
                        if (mediaIcon != null) ...[
                          Icon(mediaIcon, size: 16, color: Colors.grey),
                          const SizedBox(width: 5),
                        ],
                        Expanded(
                          child: Text(
                            lastMsg,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),

              // เวลา
              Text(
                timeText,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
