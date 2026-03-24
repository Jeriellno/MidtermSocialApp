// models/post_model.dart
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';

enum MediaType { none, image, video }

class Post {
  final String id;
  final String authorName;
  final String authorId;
  final String headline;
  final String content;
  final String avatarUrl;
  final String? attachmentUrl;
  final MediaType mediaType;
  final int likes;
  final List<String> likedBy;
  final bool isLiked;
  final bool hasStory;
  final DateTime timestamp;
  final List<String> comments;

  Post({
    required this.id,
    required this.authorName,
    required this.authorId,
    required this.headline,
    required this.content,
    required this.avatarUrl,
    this.attachmentUrl,
    this.mediaType = MediaType.none,
    this.likes = 0,
    this.likedBy = const [],
    this.isLiked = false,
    this.hasStory = false,
    required this.timestamp,
    List<String>? comments,
  }) : comments = comments ?? [];

  Post copyWith({
    String? id,
    String? authorName,
    String? authorId,
    String? headline,
    String? content,
    String? avatarUrl,
    String? attachmentUrl,
    MediaType? mediaType,
    int? likes,
    List<String>? likedBy,
    bool? isLiked,
    bool? hasStory,
    DateTime? timestamp,
    List<String>? comments,
  }) {
    return Post(
      id: id ?? this.id,
      authorName: authorName ?? this.authorName,
      authorId: authorId ?? this.authorId,
      headline: headline ?? this.headline,
      content: content ?? this.content,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      attachmentUrl: attachmentUrl ?? this.attachmentUrl,
      mediaType: mediaType ?? this.mediaType,
      likes: likes ?? this.likes,
      likedBy: likedBy ?? this.likedBy,
      isLiked: isLiked ?? this.isLiked,
      hasStory: hasStory ?? this.hasStory,
      timestamp: timestamp ?? this.timestamp,
      comments: comments ?? this.comments,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'authorName': authorName,
      'authorId': authorId,
      'headline': headline,
      'content': content,
      'avatarUrl': avatarUrl,
      'attachmentUrl': attachmentUrl,
      'mediaType': mediaType.index,
      'likes': likes,
      'likedBy': likedBy,
      'hasStory': hasStory,
      'timestamp': FieldValue.serverTimestamp(),
      'comments': comments.map((c) {
        try {
          return jsonDecode(c);
        } catch (_) {
          return c;
        }
      }).toList(),
    };
  }

  factory Post.fromMap(Map<String, dynamic> map, String id,
      {String currentUserId = ''}) {
    final likedBy =
        (map['likedBy'] as List?)?.whereType<String>().toList() ?? [];
    return Post(
      id: id,
      authorName: map['authorName'] ?? 'Unknown',
      authorId: map['authorId'] ?? '',
      headline: map['headline'] ?? '',
      content: map['content'] ?? '',
      avatarUrl: map['avatarUrl'] ?? '',
      attachmentUrl: map['attachmentUrl'],
      mediaType: MediaType.values[map['mediaType'] ?? 0],
      likes: (map['likes'] is int
          ? map['likes']
          : int.tryParse('${map['likes']}') ?? 0),
      likedBy: likedBy,
      isLiked: currentUserId.isNotEmpty && likedBy.contains(currentUserId),
      hasStory: map['hasStory'] ?? false,
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      // FIX: Handle Timestamp serialization before jsonEncode
      comments: (map['comments'] as List?)?.map((c) {
            if (c is String) {
              return c; // Already a JSON string
            }
            if (c is Map) {
              // Create a mutable copy to modify before encoding
              final commentMap = Map<String, dynamic>.from(c);
              if (commentMap['timestamp'] is Timestamp) {
                commentMap['timestamp'] = (commentMap['timestamp'] as Timestamp)
                    .toDate()
                    .toIso8601String();
              }
              return jsonEncode(commentMap);
            }
            return c.toString(); // Fallback
          }).toList() ??
          [],
    );
  }
}
