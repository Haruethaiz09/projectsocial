import 'package:cloud_firestore/cloud_firestore.dart';

class Conversation {
  final String id;
  final List<String> participants;
  final String? lastMessage;
  final String? lastSenderId;
  final DateTime? updatedAt;

  /// ใช้ Map แบบเจาะจงประเภทให้ชัด ๆ
  final Map<String, String>? names;

  Conversation({
    required this.id,
    required this.participants,
    this.lastMessage,
    this.lastSenderId,
    this.updatedAt,
    this.names,
  });

  /// helper: คืนชื่อที่ map ไว้ให้ uid นั้น
  String? nameFor(String uid) => names?[uid];

  factory Conversation.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final ts = data['updatedAt'] as Timestamp?;
    final namesRaw = data['names'];

    return Conversation(
      id: doc.id,
      participants: List<String>.from(data['participants'] ?? []),
      lastMessage: data['lastMessage'] as String?,
      lastSenderId: data['lastSenderId'] as String?,
      updatedAt: ts?.toDate(),
      // 👉 แปลงให้เป็น Map<String, String> แบบชัดเจน
      names: (namesRaw is Map) ? Map<String, String>.from(namesRaw) : null,
    );
  }
}
