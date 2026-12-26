import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'package:my_mate/screens/upload_screen.dart';
import 'package:my_mate/screens/profile_screen.dart';
import './local_post_repositary.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final LocalPostRepository _repository = LocalPostRepository();
  final PageController _pageController = PageController();

  List<Map<String, dynamic>> _posts = [];

  bool _loading = true;
  bool _routeVisible = true;

  int _currentIndex = 0;

  static const String _userId = 'local_user';

  @override
  void initState() {
    super.initState();
    _loadPosts(shuffle: true);
  }

  void _loadPosts({bool shuffle = false, String? openPostId}) {
    final posts = _repository.getPosts();

    if (shuffle) {
      posts.shuffle();
    }

    if (openPostId != null) {
      final selectedIndex = posts.indexWhere(
        (post) => post['id'].toString() == openPostId,
      );

      if (selectedIndex >= 0) {
        final selected = posts.removeAt(selectedIndex);
        posts.insert(0, selected);
      }
    }

    if (!mounted) return;

    setState(() {
      _posts = posts;
      _loading = false;

      if (openPostId != null && posts.isNotEmpty) {
        _currentIndex = 0;
      } else if (_currentIndex >= posts.length) {
        _currentIndex = posts.isEmpty ? 0 : posts.length - 1;
      }
    });

    if (openPostId != null && posts.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pageController.hasClients) {
          _pageController.jumpToPage(0);
        }
      });
    }
  }

  Future<void> _refreshPosts() async {
    setState(() => _loading = true);
    _loadPosts();
  }

  Future<void> _openScreen(Widget screen) async {
    setState(() => _routeVisible = false);

    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    if (!mounted) return;

    setState(() => _routeVisible = true);
    _loadPosts();
  }

  Future<void> _openProfile() async {
    setState(() => _routeVisible = false);

    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileScreen(onOpenReel: _returnToReel),
      ),
    );

    if (!mounted) return;

    setState(() => _routeVisible = true);

    if (result != null && result.isNotEmpty) {
      _loadPosts(openPostId: result);
    } else {
      _loadPosts();
    }
  }

  void _returnToReel(String postId) {
    Navigator.pop(context, postId);
  }

  Future<void> _toggleLike(String postId) async {
    await _repository.toggleLike(postId: postId, userId: _userId);

    _loadPosts();
  }

  Future<void> _recreate(String postId) async {
    await _repository.addWish(postId: postId);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Added to your Wish List'),
        backgroundColor: Color(0xFFE91E63),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _showComments(Map<String, dynamic> post) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF171717),
      builder: (context) {
        return _CommentsSheet(
          post: post,
          repository: _repository,
          userId: _userId,
          onCommentAdded: _loadPosts,
        );
      },
    );

    if (mounted) _loadPosts();
  }

  void _onPageChanged(int index) {
    setState(() => _currentIndex = index);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        bottom: false,
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: Color(0xFFE91E63)),
              )
            : _posts.isEmpty
            ? const _EmptyFeed()
            : PageView.builder(
                controller: _pageController,
                scrollDirection: Axis.vertical,
                itemCount: _posts.length,
                onPageChanged: _onPageChanged,
                itemBuilder: (context, index) {
                  final post = _posts[index];

                  return _ReelItem(
                    key: ValueKey(post['id']),
                    post: post,
                    isActive: _routeVisible && index == _currentIndex,
                    repository: _repository,
                    onLike: () => _toggleLike(post['id'].toString()),
                    onComment: () => _showComments(post),
                    onRecreate: () => _recreate(post['id'].toString()),
                  );
                },
              ),
      ),
      bottomNavigationBar: _BottomNavigation(
        onUpload: () => _openScreen(const UploadScreen()),
        onProfile: _openProfile,
      ),
    );
  }
}

// --------------------------------------------------
// EMPTY FEED
// --------------------------------------------------

class _EmptyFeed extends StatelessWidget {
  const _EmptyFeed();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.video_collection_outlined,
              color: Colors.white54,
              size: 65,
            ),
            SizedBox(height: 20),
            Text(
              'No Reels Yet',
              style: TextStyle(
                color: Colors.white,
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 10),
            Text(
              'Upload your first video to get started.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// REEL ITEM
// --------------------------------------------------

class _ReelItem extends StatefulWidget {
  final Map<String, dynamic> post;
  final bool isActive;
  final LocalPostRepository repository;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final VoidCallback onRecreate;

  const _ReelItem({
    super.key,
    required this.post,
    required this.isActive,
    required this.repository,
    required this.onLike,
    required this.onComment,
    required this.onRecreate,
  });

  @override
  State<_ReelItem> createState() => _ReelItemState();
}

class _ReelItemState extends State<_ReelItem> {
  VideoPlayerController? _controller;

  bool _isLoading = true;
  bool _hasError = false;
  bool _isLiked = false;
  bool _isPaused = false;

  int _loadToken = 0;

  @override
  void initState() {
    super.initState();
    _updateLikeStatus();

    if (widget.isActive) {
      _loadVideo();
    }
  }

  @override
  void didUpdateWidget(covariant _ReelItem oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.isActive != widget.isActive) {
      if (widget.isActive) {
        _loadVideo();
      } else {
        _disposeVideo();
      }
    }

    if (oldWidget.post != widget.post) {
      _updateLikeStatus();
    }
  }

  void _updateLikeStatus() {
    final likes = List<String>.from(widget.post['likes'] ?? []);

    _isLiked = likes.contains('local_user');
  }

  String _mimeType(String name) {
    final extension = name.split('.').last.toLowerCase();

    switch (extension) {
      case 'webm':
        return 'video/webm';
      case 'mov':
        return 'video/quicktime';
      case 'm4v':
        return 'video/x-m4v';
      case 'ogg':
        return 'video/ogg';
      default:
        return 'video/mp4';
    }
  }

  Future<void> _loadVideo() async {
    if (!mounted || !widget.isActive) return;

    // Avoid loading the same active controller again.
    if (_controller != null && _controller!.value.isInitialized) {
      if (!_isPaused) {
        await _controller!.play();
      }
      return;
    }

    final token = ++_loadToken;

    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final id = widget.post['id'].toString();

      final Uint8List? bytes = await widget.repository.getVideoBytes(id);

      if (!mounted || !widget.isActive || token != _loadToken) {
        return;
      }

      if (bytes == null || bytes.isEmpty) {
        throw Exception('Video not found');
      }

      final name = widget.post['videoName']?.toString() ?? 'video.mp4';

      final uri = Uri.dataFromBytes(bytes, mimeType: _mimeType(name));

      final controller = VideoPlayerController.networkUrl(uri);

      await controller.initialize();
      await controller.setLooping(true);

      if (!mounted || !widget.isActive || token != _loadToken) {
        await controller.dispose();
        return;
      }

      _controller = controller;

      if (!_isPaused) {
        await controller.play();
      }

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || token != _loadToken) return;

      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  Future<void> _disposeVideo() async {
    // Invalidate any pending video loading operation.
    _loadToken++;

    final controller = _controller;
    _controller = null;

    if (controller != null) {
      await controller.pause();
      await controller.dispose();
    }

    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }
  }

  Future<void> _togglePlayback() async {
    final controller = _controller;

    if (controller == null || !controller.value.isInitialized) {
      return;
    }

    if (controller.value.isPlaying) {
      await controller.pause();

      if (mounted) {
        setState(() => _isPaused = true);
      }
    } else {
      await controller.play();

      if (mounted) {
        setState(() => _isPaused = false);
      }
    }
  }

  @override
  void dispose() {
    _loadToken++;
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caption = widget.post['caption']?.toString() ?? '';
    final author = widget.post['authorName']?.toString() ?? 'User';

    final likes = List<String>.from(widget.post['likes'] ?? []);
    final comments = List.from(widget.post['comments'] ?? []);

    return Stack(
      fit: StackFit.expand,
      children: [
        // Video background.
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _togglePlayback,
          child: Container(
            color: Colors.black,
            alignment: Alignment.center,
            child: _buildVideo(),
          ),
        ),

        // Bottom gradient.
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.transparent,
                  Color(0xCC000000),
                ],
                stops: [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ),

        // Author and caption.
        Positioned(
          left: 18,
          right: 90,
          bottom: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '@$author',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (caption.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  caption,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ],
          ),
        ),

        // Right action buttons.
        Positioned(
          right: 12,
          bottom: 25,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _ActionButton(
                icon: _isLiked ? Icons.favorite : Icons.favorite_border,
                color: _isLiked ? Colors.pinkAccent : Colors.white,
                label: likes.length.toString(),
                onTap: widget.onLike,
              ),
              const SizedBox(height: 22),
              _ActionButton(
                icon: Icons.mode_comment_outlined,
                label: comments.length.toString(),
                onTap: widget.onComment,
              ),
              const SizedBox(height: 22),
              _ActionButton(
                icon: Icons.replay_circle_filled_outlined,
                label: 'Recreate',
                onTap: widget.onRecreate,
              ),
            ],
          ),
        ),

        // Dedicated play / pause button.
        if (!_isLoading && !_hasError)
          Center(
            child: AnimatedOpacity(
              opacity: _isPaused ? 1 : 0.0,
              duration: const Duration(milliseconds: 180),
              child: IgnorePointer(
                ignoring: !_isPaused,
                child: GestureDetector(
                  onTap: _togglePlayback,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.35),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_circle_fill,
                      color: Colors.white,
                      size: 68,
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Small pause control at the top.
        if (!_isLoading && !_hasError)
          Positioned(
            top: 14,
            right: 16,
            child: Material(
              color: Colors.black.withValues(alpha: 0.35),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _togglePlayback,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(
                    _isPaused ? Icons.play_arrow : Icons.pause,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildVideo() {
    if (_isLoading) {
      return const CircularProgressIndicator(color: Colors.pinkAccent);
    }

    if (_hasError || _controller == null) {
      return const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.videocam_off_outlined, color: Colors.white54, size: 55),
          SizedBox(height: 10),
          Text('Unable to play video', style: TextStyle(color: Colors.white70)),
        ],
      );
    }

    if (!_controller!.value.isInitialized) {
      return const CircularProgressIndicator(color: Colors.pinkAccent);
    }

    return Center(
      child: AspectRatio(
        aspectRatio: _controller!.value.aspectRatio > 0
            ? _controller!.value.aspectRatio
            : 9 / 16,
        child: VideoPlayer(_controller!),
      ),
    );
  }
}

// --------------------------------------------------
// ACTION BUTTON
// --------------------------------------------------

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// COMMENTS BOTTOM SHEET
// --------------------------------------------------

class _CommentsSheet extends StatefulWidget {
  final Map<String, dynamic> post;
  final LocalPostRepository repository;
  final String userId;
  final VoidCallback onCommentAdded;

  const _CommentsSheet({
    required this.post,
    required this.repository,
    required this.userId,
    required this.onCommentAdded,
  });

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final TextEditingController _commentController = TextEditingController();

  bool _sending = false;

  List<Map<String, dynamic>> get _comments {
    return List<Map<String, dynamic>>.from(
      (widget.post['comments'] ?? []).map(
        (item) => Map<String, dynamic>.from(item),
      ),
    );
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();

    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);

    try {
      await widget.repository.addComment(
        postId: widget.post['id'].toString(),
        userId: widget.userId,
        userName: 'You',
        text: text,
      );

      widget.onCommentAdded();

      if (!mounted) return;

      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Comment failed: $e')));
      }
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: bottomInset,
          left: 16,
          right: 16,
          top: 18,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white30,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Comments',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
            const SizedBox(height: 16),
            Flexible(
              child: _comments.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(25),
                        child: Text(
                          'No comments yet.',
                          style: TextStyle(color: Colors.white54),
                        ),
                      ),
                    )
                  : ListView.builder(
                      shrinkWrap: true,
                      itemCount: _comments.length,
                      itemBuilder: (context, index) {
                        final comment = _comments[index];

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(
                            backgroundColor: Color(0xFFE91E63),
                            child: Icon(Icons.person, color: Colors.white),
                          ),
                          title: Text(
                            comment['userName']?.toString() ?? 'User',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            comment['text']?.toString() ?? '',
                            style: const TextStyle(color: Colors.white70),
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: 'Write a comment...',
                      hintStyle: const TextStyle(color: Colors.white54),
                      filled: true,
                      fillColor: const Color(0xFF292929),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _sending ? null : _sendComment,
                  icon: const Icon(Icons.send, color: Colors.pinkAccent),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// BOTTOM NAVIGATION
// --------------------------------------------------

class _BottomNavigation extends StatelessWidget {
  final VoidCallback onUpload;
  final VoidCallback onProfile;

  const _BottomNavigation({required this.onUpload, required this.onProfile});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.black,
        border: Border(top: BorderSide(color: Color(0xFF292929))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              _navItem(Icons.home_filled, 'Home', true, () {}),
              _navItem(Icons.add_box_outlined, 'Upload', false, onUpload),
              _navItem(Icons.person_outline, 'Profile', false, onProfile),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem(
    IconData icon,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: selected ? Colors.white : Colors.white60,
              size: 27,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white60,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
