import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:my_mate/storage/video_storage.dart';

class LocalPostRepository {
  static Box<Map> get _posts => Hive.box<Map>('posts');
  static Box<Map> get _wishes => Hive.box<Map>('wishes');

  // Initialize platform-specific video storage.
  static Future<void> init() async {
    try {
      await VideoStorage.init();

      debugPrint('VIDEO STORAGE: Initialized');

      await migrateOldPosts();
    } catch (e, stackTrace) {
      debugPrint('DATABASE INIT ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // Save video.
  static Future<void> _saveVideo(String id, Uint8List bytes) async {
    debugPrint('VIDEO SAVE: $id');
    debugPrint('VIDEO SIZE: ${bytes.length} bytes');

    if (bytes.isEmpty) {
      throw Exception('Selected video is empty.');
    }

    await VideoStorage.save(id, bytes);

    debugPrint('VIDEO SAVE SUCCESS');
  }

  // Read video.
  Future<Uint8List?> getVideoBytes(String id) async {
    try {
      final result = await VideoStorage.read(id);

      if (result == null) return null;

      return Uint8List.fromList(result);
    } catch (e, stackTrace) {
      debugPrint('VIDEO READ ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  // Migrate old Hive videos.
  static Future<void> migrateOldPosts() async {
    for (final entry in _posts.toMap().entries) {
      final post = Map<String, dynamic>.from(entry.value);

      final oldBytes = post['videoBytes'];

      if (oldBytes == null) continue;

      try {
        late final Uint8List bytes;

        if (oldBytes is Uint8List) {
          bytes = oldBytes;
        } else if (oldBytes is List) {
          bytes = Uint8List.fromList(List<int>.from(oldBytes));
        } else {
          continue;
        }

        await _saveVideo(entry.key.toString(), bytes);

        post.remove('videoBytes');

        await _posts.put(entry.key, post);

        debugPrint('OLD VIDEO MIGRATED: ${entry.key}');
      } catch (e) {
        debugPrint('VIDEO MIGRATION ERROR: $e');
      }
    }
  }

  // Get posts.
  List<Map<String, dynamic>> getPosts() {
    final posts = _posts.values.map((post) {
      final data = Map<String, dynamic>.from(post);

      data.remove('videoBytes');

      return data;
    }).toList();

    posts.sort((a, b) {
      final dateA = a['createdAt'] as int? ?? 0;
      final dateB = b['createdAt'] as int? ?? 0;

      return dateB.compareTo(dateA);
    });

    return posts;
  }

  // Add video post.
  Future<String> addPost({
    required XFile video,
    required String caption,
    required String authorName,
  }) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();

    try {
      debugPrint('POST: Reading video...');

      final bytes = await video.readAsBytes();

      await _saveVideo(id, bytes);

      final post = <String, dynamic>{
        'id': id,
        'caption': caption.trim(),
        'authorName': authorName.trim().isEmpty ? 'You' : authorName.trim(),
        'videoName': video.name,
        'likes': <String>[],
        'comments': <Map<String, dynamic>>[],
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      };

      await _posts.put(id, post);

      debugPrint('POST SUCCESS: $id');

      return id;
    } catch (e, stackTrace) {
      debugPrint('ADD POST ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);

      try {
        await VideoStorage.delete(id);
      } catch (_) {}

      rethrow;
    }
  }

  // Toggle like.
  Future<void> toggleLike({
    required String postId,
    required String userId,
  }) async {
    final post = _posts.get(postId);

    if (post == null) return;

    final updated = Map<String, dynamic>.from(post);

    final likes = List<String>.from(updated['likes'] ?? []);

    if (likes.contains(userId)) {
      likes.remove(userId);
    } else {
      likes.add(userId);
    }

    updated['likes'] = likes;

    await _posts.put(postId, updated);
  }

  // Add comment.
  Future<void> addComment({
    required String postId,
    required String userId,
    required String userName,
    required String text,
  }) async {
    final post = _posts.get(postId);

    if (post == null || text.trim().isEmpty) return;

    final updated = Map<String, dynamic>.from(post);

    final comments = List<Map<String, dynamic>>.from(
      (updated['comments'] ?? []).map(
        (item) => Map<String, dynamic>.from(item),
      ),
    );

    comments.add({
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'userId': userId,
      'userName': userName,
      'text': text.trim(),
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });

    updated['comments'] = comments;

    await _posts.put(postId, updated);
  }

  // Add wish.
  Future<void> addWish({required String postId}) async {
    final post = _posts.get(postId);

    if (post == null || _wishes.containsKey(postId)) {
      return;
    }

    await _wishes.put(postId, {
      'id': postId,
      'creatorName': post['authorName'] ?? '',
      'caption': post['caption'] ?? '',
      'videoName': post['videoName'] ?? '',
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  // Get wishes.
  List<Map<String, dynamic>> getWishes() {
    return _wishes.values
        .map((wish) => Map<String, dynamic>.from(wish))
        .toList();
  }

  // Remove wish.
  Future<void> removeWish(String postId) async {
    await _wishes.delete(postId);
  }

  // Delete post, video and wish.
  Future<void> deletePost(String postId) async {
    try {
      await VideoStorage.delete(postId);

      await _posts.delete(postId);
      await _wishes.delete(postId);

      debugPrint('POST DELETED: $postId');
    } catch (e, stackTrace) {
      debugPrint('DELETE POST ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }
}
