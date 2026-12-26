import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_mate/screens/local_post_repositary.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _captionController = TextEditingController();

  final LocalPostRepository _repository = LocalPostRepository();

  XFile? _selectedVideo;
  VideoPlayerController? _videoController;

  bool _isPicking = false;
  bool _isInitializing = false;
  bool _isUploading = false;

  Future<void> _pickVideo() async {
    if (_isPicking || _isUploading) return;

    setState(() => _isPicking = true);

    try {
      final video = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 3),
      );

      if (video == null || !mounted) return;

      setState(() => _isInitializing = true);

      final VideoPlayerController controller;

      if (kIsWeb) {
        controller = VideoPlayerController.networkUrl(Uri.parse(video.path));
      } else {
        controller = VideoPlayerController.file(File(video.path));
      }

      await controller.initialize();
      await controller.setLooping(true);

      if (!mounted) {
        await controller.dispose();
        return;
      }

      final oldController = _videoController;

      setState(() {
        _selectedVideo = video;
        _videoController = controller;
        _isInitializing = false;
      });

      await oldController?.dispose();
    } catch (e, stackTrace) {
      debugPrint('VIDEO PICK ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() => _isInitializing = false);
      _showMessage('Unable to open video: $e');
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  Future<void> _removeVideo() async {
    final controller = _videoController;

    setState(() {
      _selectedVideo = null;
      _videoController = null;
    });

    await controller?.dispose();
  }

  Future<void> _uploadVideo() async {
    if (_selectedVideo == null || _isUploading) return;

    final video = _selectedVideo!;

    setState(() => _isUploading = true);

    try {
      final preferences = await SharedPreferences.getInstance();

      final authorName = preferences.getString('profile_name')?.trim() ?? '';

      await _repository.addPost(
        video: video,
        caption: _captionController.text.trim(),
        authorName: authorName.isEmpty ? 'You' : authorName,
      );

      if (!mounted) return;

      await _videoController?.dispose();
      _videoController = null;
      _selectedVideo = null;

      _captionController.clear();

      setState(() => _isUploading = false);

      // Return to Home. Home refreshes the feed automatically.
      Navigator.pop(context, true);
    } catch (e, stackTrace) {
      debugPrint('LOCAL VIDEO POST ERROR: $e');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() => _isUploading = false);

      _showMessage('Posting failed: $e');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF292929),
      ),
    );
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _captionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Create Reel',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 40,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Share your moment',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Choose a video and share it.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.55),
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 25),

                    AspectRatio(
                      aspectRatio: 9 / 14,
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF171717),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFF333333)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _buildPreview(),
                      ),
                    ),

                    const SizedBox(height: 20),

                    OutlinedButton.icon(
                      onPressed: _isPicking || _isInitializing || _isUploading
                          ? null
                          : _pickVideo,
                      icon: const Icon(Icons.video_library_outlined),
                      label: Text(
                        _selectedVideo == null
                            ? 'Select from Gallery'
                            : 'Change Video',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white38),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),

                    if (_selectedVideo != null) ...[
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _isUploading ? null : _removeVideo,
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Remove Video'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70,
                        ),
                      ),
                    ],

                    const SizedBox(height: 22),

                    TextField(
                      controller: _captionController,
                      enabled: !_isUploading,
                      maxLength: 300,
                      maxLines: 3,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Write a caption...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        filled: true,
                        fillColor: const Color(0xFF171717),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    if (_isUploading) ...[
                      const LinearProgressIndicator(color: Color(0xFFE879A8)),
                      const SizedBox(height: 10),
                      const Text(
                        'Saving your video...',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 12),
                    ],

                    ElevatedButton.icon(
                      onPressed:
                          _selectedVideo != null &&
                              !_isUploading &&
                              !_isInitializing
                          ? _uploadVideo
                          : null,
                      icon: _isUploading
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(_isUploading ? 'Posting...' : 'Post Reel'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 17),
                        backgroundColor: const Color(0xFFE879A8),
                        foregroundColor: Colors.black,
                        disabledBackgroundColor: Colors.white24,
                        disabledForegroundColor: Colors.white54,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPreview() {
    if (_isPicking || _isInitializing) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFE879A8)),
      );
    }

    final controller = _videoController;

    if (controller != null && controller.value.isInitialized) {
      return GestureDetector(
        onTap: () {
          setState(() {
            if (controller.value.isPlaying) {
              controller.pause();
            } else {
              controller.play();
            }
          });
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: controller.value.size.width,
                  height: controller.value.size.height,
                  child: VideoPlayer(controller),
                ),
              ),
            ),
            if (!controller.value.isPlaying)
              const Icon(Icons.play_circle_fill, color: Colors.white, size: 65),
          ],
        ),
      );
    }

    return InkWell(
      onTap: _pickVideo,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_circle_outline, color: Colors.white, size: 65),
          const SizedBox(height: 15),
          const Text(
            'Select a Video',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose a video from your device',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.5),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
