import 'package:cloud_firestore/cloud_firestore.dart';
import 'comment.dart';

class Post {
  final String id;
  final String userId;
  final String userName;
  final String text;
  final String mediaUrl;
  final String mediaType;
  final String? thumbnailUrl;
  final List<String> likes;
  final List<Comment> comments;
  final DateTime timestamp;
  final Map<String, List<String>> reactions;

  Post({
    required this.id,
    required this.userId,
    required this.userName,
    required this.text,
    this.mediaUrl = '',
    this.mediaType = 'none',
    this.thumbnailUrl,
    this.likes = const [],
    this.comments = const [],
    required this.timestamp,
    this.reactions = const {},
  });

  // -------- Factory: From JSON ----------
  factory Post.fromJson(Map<String, dynamic> json) {
    final rawReactions = json['reactions'];

    final Map<String, List<String>> reactions = {};

    if (rawReactions is Map) {
      rawReactions.forEach((key, value) {
        final emoji = key.toString();
        if (value is List) {
          reactions[emoji] = value.map((e) => e.toString()).toList();
        } else {
          reactions[emoji] = [];
        }
      });
    }

    return Post(
      id: json['id'] ?? '',
      userId: json['userId'] ?? '',
      userName: json['userName'] ?? '',
      text: json['text'] ?? '',
      mediaUrl: json['mediaUrl'] ?? '',
      mediaType: json['mediaType'] ?? 'none',
      thumbnailUrl: json['thumbnailUrl'],
      likes: List<String>.from(json['likes'] ?? []),
      comments: (json['comments'] is List)
          ? (json['comments'] as List).map((c) => Comment.fromJson(c)).toList()
          : [],
      reactions: reactions,
      timestamp: (json['timestamp'] is Timestamp)
          ? (json['timestamp'] as Timestamp).toDate()
          : DateTime.tryParse(json['timestamp']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  // ---------- Convert to JSON ----------
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'text': text,
      'mediaUrl': mediaUrl,
      'mediaType': mediaType,
      'thumbnailUrl': thumbnailUrl,
      'likes': likes,
      'comments': comments.map((c) => c.toJson()).toList(),
      'reactions': reactions,
      'timestamp': Timestamp.fromDate(timestamp),
    };
  }

  // ---------- CopyWith ----------
  Post copyWith({
    String? id,
    String? userId,
    String? userName,
    String? text,
    String? mediaUrl,
    String? mediaType,
    String? thumbnailUrl,
    List<String>? likes,
    List<Comment>? comments,
    Map<String, List<String>>? reactions,
    DateTime? timestamp,
  }) {
    return Post(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      text: text ?? this.text,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      reactions: reactions ?? this.reactions,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  // ✅ นับจำนวน reaction รวมทั้งหมด
  int get reactionCount {
    int total = 0;
    reactions.forEach((key, users) {
      total += users.length;
    });
    return total;
  }

  // ✅ หาว่าผู้ใช้คนปัจจุบันกด emoji อะไร
  String? myReaction(String currentUserId) {
    for (final entry in reactions.entries) {
      if (entry.value.contains(currentUserId)) {
        return entry.key; // emoji
      }
    }
    return null;
  }
}
