import 'package:cloud_firestore/cloud_firestore.dart';
// lib/features/chat/domain/entities/conversation.dart
class Conversation {
  final String id;
  final List<String> participants; // uid ของผู้เข้าร่วม
  final String? lastMessage;       // ข้อความล่าสุด เช่น "สวัสดี", "[video]"
  final DateTime? updatedAt;       // เวลาอัปเดตล่าสุด
  final Map<String, dynamic>? names; // mapping uid → displayName (ถ้ามี)

  Conversation({
    required this.id,
    required this.participants,
    this.lastMessage,
    this.updatedAt,
    this.names,
  });

  factory Conversation.fromMap(Map<String, dynamic> map, String id) {
    return Conversation(
      id: id,
      participants: List<String>.from(map['participants'] ?? []),
      lastMessage: map['lastMessage'] as String?,
      updatedAt: map['lastAt'] != null
          ? (map['lastAt'] as Timestamp).toDate()
          : null,
      names: map['names'] != null
          ? Map<String, dynamic>.from(map['names'])
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'participants': participants,
      'lastMessage': lastMessage ?? '',
      'lastAt': updatedAt,
      'names': names ?? {},
    };
  }
}
