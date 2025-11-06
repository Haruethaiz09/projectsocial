// lib/features/chat/domain/entities/message.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String convoId;
  final String senderId;
  final String type;
  final String text;
  final String mediaUrl;
  final String thumbnailUrl;
  final int durationMs;
  final DateTime? createdAt;

  ChatMessage({
    required this.id,
    required this.convoId,
    required this.senderId,
    required this.type,
    required this.text,
    required this.mediaUrl,
    required this.thumbnailUrl,
    required this.durationMs,
    required this.createdAt,
  });

  factory ChatMessage.fromMap(Map<String, dynamic> map, String id, String convoId) {
    DateTime? created;
    final raw = map['createdAt'];

    // ✅ ตรงนี้ตอนแรกแดง เพราะยังไม่ได้ import cloud_firestore.dart
    if (raw is Timestamp) {
      created = raw.toDate();
    } else if (raw is DateTime) {
      created = raw;
    } else {
      created = null;
    }

    return ChatMessage(
      id: id,
      convoId: convoId,
      senderId: (map['senderId'] ?? '').toString(),
      type: (map['type'] ?? 'text').toString(),
      text: (map['text'] ?? '').toString(),
      mediaUrl: (map['mediaUrl'] ?? '').toString(),
      thumbnailUrl: (map['thumbnailUrl'] ?? '').toString(),
      durationMs: (map['durationMs'] ?? 0) is int ? map['durationMs'] : 0,
      createdAt: created,
    );
  }
}
