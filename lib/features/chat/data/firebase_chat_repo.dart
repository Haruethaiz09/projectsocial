import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

import '../domain/entities/message.dart';
import '../domain/entities/conversation.dart';

/// ===== ตั้งค่าตรงนี้ให้ตรงกับ Firestore ของคุณ =====
/// คุณมี index อยู่ที่: conversations (members + updatedAt)
const String kConvoCollection = 'conversations';
const String kParticipantsKey = 'members';      // เดิมคุณใช้ members
const String kTimestampKey   = 'updatedAt';     // เดิมคุณใช้ updatedAt
const String kNamesKey       = 'names';         // ถ้าไม่มี ปล่อยค่านี้ไว้

class FirebaseChatRepo {
  final _db = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> conversationsCol() =>
      _db.collection(kConvoCollection);

  CollectionReference<Map<String, dynamic>> messagesCol(String convoId) =>
      conversationsCol().doc(convoId).collection('messages');

  // ---------- Stream รายชื่อห้องแชทของผู้ใช้ ----------
  Stream<List<Conversation>> streamUserConversations(String userId) async* {
    try {
      final ref = conversationsCol()
          .where(kParticipantsKey, arrayContains: userId)
          .orderBy(kTimestampKey, descending: true);

      yield* ref.snapshots().map((snap) {
        return snap.docs.map((doc) {
          final data = doc.data();

          // names -> Map<String, String>?
          Map<String, String>? names;
          final rawNames = data[kNamesKey];
          if (rawNames is Map) {
            names = rawNames.map<String, String>(
              (k, v) => MapEntry(k.toString(), (v ?? '').toString()),
            );
          }

          // updatedAt/lastAt -> DateTime?
          DateTime? updatedAt;
          final ts = data[kTimestampKey] ?? data['lastAt'];
          if (ts is Timestamp) {
            updatedAt = ts.toDate();
          } else if (ts is DateTime) {
            updatedAt = ts;
          }

          return Conversation(
            id: doc.id,
            participants: List<String>.from(data[kParticipantsKey] ?? const []),
            lastMessage: (data['lastMessage'] ?? '').toString(),
            updatedAt: updatedAt,
            names: names,
          );
        }).toList();
      });
    } on FirebaseException catch (e) {
      debugPrint('streamUserConversations error: ${e.message}');
      rethrow;
    }
  }

  // ---------- ส่งข้อความปกติ ----------
  Future<void> sendText({
    required String convoId,
    required String senderId,
    required String text,
    List<String>? participantsIfNew, // ใช้ตอนยังไม่มีห้อง
  }) async {
    final msgRef = messagesCol(convoId).doc();
    await msgRef.set({
      'senderId': senderId,
      'type': 'text',
      'text': text,
      'mediaUrl': '',
      'thumbnailUrl': '',
      'durationMs': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // อัปเดตหัวข้อห้อง (merge กันเคสยังไม่เคยมีเอกสารห้อง)
    await conversationsCol().doc(convoId).set({
      if (participantsIfNew != null) kParticipantsKey: participantsIfNew,
      'lastMessage': text,
      kTimestampKey: FieldValue.serverTimestamp(),
      'lastSender': senderId,
    }, SetOptions(merge: true));
  }

  // ---------- ส่งวิดีโอ ----------
  Future<void> sendVideo({
    required String convoId,
    required String senderId,
    required XFile pickedVideo,
    List<String>? participantsIfNew,
  }) async {
    // 1) ทำ Thumbnail
    final thumbData = await VideoThumbnail.thumbnailData(
      video: pickedVideo.path,
      imageFormat: ImageFormat.JPEG,
      maxWidth: 512,
      quality: 70,
    );

    // 2) อัปโหลด Storage
    final ts = DateTime.now().millisecondsSinceEpoch;
    final videoRef = _storage.ref('$kConvoCollection/$convoId/videos/$ts.mp4');
    final thumbRef = _storage.ref('$kConvoCollection/$convoId/thumbs/$ts.jpg');

    final videoSnap = await videoRef.putFile(
      File(pickedVideo.path),
      SettableMetadata(contentType: 'video/mp4'),
    );
    final videoUrl = await videoSnap.ref.getDownloadURL();

    String thumbUrl = '';
    if (thumbData != null) {
      final thumbSnap = await thumbRef.putData(
        thumbData,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      thumbUrl = await thumbSnap.ref.getDownloadURL();
    }

    // 3) หา duration (ออปชัน)
    int durationMs = 0;
    try {
      final ctrl = VideoPlayerController.file(File(pickedVideo.path));
      await ctrl.initialize();
      durationMs = ctrl.value.duration.inMilliseconds;
      await ctrl.dispose();
    } catch (_) {}

    // 4) เพิ่ม message
    final doc = messagesCol(convoId).doc();
    await doc.set({
      'senderId': senderId,
      'type': 'video',
      'text': '',
      'mediaUrl': videoUrl,
      'thumbnailUrl': thumbUrl,
      'durationMs': durationMs,
      'createdAt': FieldValue.serverTimestamp(),
    });

    // 5) อัปเดตหัวข้อห้อง (merge)
    await conversationsCol().doc(convoId).set({
      if (participantsIfNew != null) kParticipantsKey: participantsIfNew,
      'lastMessage': '[video]',
      kTimestampKey: FieldValue.serverTimestamp(),
      'lastSender': senderId,
    }, SetOptions(merge: true));
  }

  // ---------- Stream messages ----------
  Stream<List<ChatMessage>> streamMessages(String convoId) {
    return messagesCol(convoId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) =>
            snap.docs.map((d) => ChatMessage.fromMap(d.data(), d.id, convoId)).toList());
  }
}
