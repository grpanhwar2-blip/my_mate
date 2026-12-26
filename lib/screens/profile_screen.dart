import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:my_mate/screens/local_post_repositary.dart';

// --------------------------------------------------
// MODELS
// --------------------------------------------------

class WishListItem {
  final String id;
  final String creatorName;
  final String caption;
  final String videoUrl;
  final String? thumbnailUrl;

  const WishListItem({
    required this.id,
    required this.creatorName,
    required this.caption,
    required this.videoUrl,
    this.thumbnailUrl,
  });
}

class ProfileVideo {
  final String id;
  final String title;
  final String? thumbnailPath;

  const ProfileVideo({
    required this.id,
    required this.title,
    this.thumbnailPath,
  });
}

// --------------------------------------------------
// PROFILE SCREEN
// --------------------------------------------------

class ProfileScreen extends StatefulWidget {
  final List<WishListItem> initialWishItems;
  final List<ProfileVideo> initialVideos;

  final String initialName;
  final String initialBio;

  final VoidCallback? onHomeTap;
  final VoidCallback? onUploadTap;

  // Sends selected Wish List reel ID back to HomeScreen.
  final ValueChanged<String>? onOpenReel;

  const ProfileScreen({
    super.key,
    this.initialWishItems = const [],
    this.initialVideos = const [],
    this.initialName = '',
    this.initialBio = '',
    this.onHomeTap,
    this.onUploadTap,
    this.onOpenReel,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final LocalPostRepository _repository = LocalPostRepository();

  final ImagePicker _imagePicker = ImagePicker();

  List<WishListItem> _wishItems = [];
  List<ProfileVideo> _myVideos = [];

  Uint8List? _profileImageBytes;

  String _profileName = '';
  String _profileBio = '';

  int _totalLikes = 0;

  int _selectedTab = 0;

  bool _showSettings = false;
  bool _isLoading = true;
  bool _isSaving = false;

  static const Color _background = Colors.black;
  static const Color _cardColor = Color(0xFF171717);
  static const Color _pink = Color(0xFFE85B8B);
  static const Color _muted = Colors.white54;

  @override
  void initState() {
    super.initState();

    _profileName = widget.initialName;
    _profileBio = widget.initialBio;

    _wishItems = List.from(widget.initialWishItems);
    _myVideos = List.from(widget.initialVideos);

    _loadProfileData();
  }

  // --------------------------------------------------
  // LOAD PROFILE DATA
  // --------------------------------------------------

  Future<void> _loadProfileData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final name = prefs.getString('profile_name') ?? '';
      final bio = prefs.getString('profile_bio') ?? '';
      final imageString = prefs.getString('profile_image');

      Uint8List? imageBytes;

      if (imageString != null && imageString.isNotEmpty) {
        try {
          imageBytes = base64Decode(imageString);
        } catch (_) {
          imageBytes = null;
        }
      }

      final posts = _repository.getPosts();
      final wishes = _repository.getWishes();

      final videos = posts
          .map((post) {
            return ProfileVideo(
              id: post['id']?.toString() ?? '',
              title: post['caption']?.toString() ?? '',
            );
          })
          .where((video) => video.id.isNotEmpty)
          .toList();
      final wishItems = wishes
          .map((wish) {
            // Repository mein saved original post ID.
            final id = (wish['postId'] ?? wish['id'] ?? '').toString();

            return WishListItem(
              id: id,
              creatorName:
                  wish['creatorName']?.toString() ??
                  wish['authorName']?.toString() ??
                  'User',
              caption: wish['caption']?.toString() ?? '',
              videoUrl: wish['videoUrl']?.toString() ?? '',
              thumbnailUrl: wish['thumbnailUrl']?.toString(),
            );
          })
          .where((item) => item.id.isNotEmpty)
          .toList();

      int likes = 0;

      for (final post in posts) {
        final postLikes = post['likes'];

        if (postLikes is List) {
          likes += postLikes.length;
        }
      }

      if (!mounted) return;

      setState(() {
        _profileName = name;
        _profileBio = bio;
        _profileImageBytes = imageBytes;

        _myVideos = videos;
        _wishItems = wishItems;

        _totalLikes = likes;

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load profile data.')),
      );
    }
  }

  Future<void> _refreshProfile() async {
    await _loadProfileData();
  }

  // --------------------------------------------------
  // PROFILE IMAGE
  // --------------------------------------------------

  Future<void> _pickProfileImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: 900,
      );

      if (image == null) return;

      final bytes = await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        _profileImageBytes = bytes;
      });

      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('profile_image', base64Encode(bytes));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture updated'),
          backgroundColor: _pink,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to update profile picture.')),
      );
    }
  }

  // --------------------------------------------------
  // SAVE PROFILE DETAILS
  // --------------------------------------------------

  Future<void> _saveProfile({required String name, required String bio}) async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('profile_name', name.trim());
      await prefs.setString('profile_bio', bio.trim());

      if (!mounted) return;

      setState(() {
        _profileName = name.trim();
        _profileBio = bio.trim();
        _isSaving = false;
        _showSettings = false;
      });

      Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully'),
          backgroundColor: _pink,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => _isSaving = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to save profile.')));
    }
  }

  // --------------------------------------------------
  // EDIT PROFILE
  // --------------------------------------------------

  void _openEditProfile() {
    final nameController = TextEditingController(text: _profileName);

    final bioController = TextEditingController(text: _profileBio);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  MediaQuery.viewInsetsOf(context).bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 42,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.white30,
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),

                      const Text(
                        'Edit Profile',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 22),

                      const Text(
                        'Your Name',
                        style: TextStyle(color: Colors.white70),
                      ),

                      const SizedBox(height: 8),

                      TextField(
                        controller: nameController,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration('Enter your name'),
                      ),

                      const SizedBox(height: 18),

                      const Text(
                        'Bio',
                        style: TextStyle(color: Colors.white70),
                      ),

                      const SizedBox(height: 8),

                      TextField(
                        controller: bioController,
                        maxLines: 3,
                        maxLength: 150,
                        style: const TextStyle(color: Colors.white),
                        decoration: _inputDecoration(
                          'Write something about you',
                        ),
                      ),

                      const SizedBox(height: 15),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isSaving
                              ? null
                              : () {
                                  _saveProfile(
                                    name: nameController.text,
                                    bio: bioController.text,
                                  );
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _pink,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Save Changes',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      nameController.dispose();
      bioController.dispose();
    });
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white38),
      filled: true,
      fillColor: const Color(0xFF292929),
      counterStyle: const TextStyle(color: Colors.white38),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
    );
  }

  // --------------------------------------------------
  // WISH LIST REMOVE
  // --------------------------------------------------

  Future<void> _markWishDone(String id) async {
    try {
      await _repository.removeWish(id);

      if (!mounted) return;

      await _loadProfileData();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Removed from Wish List'),
          backgroundColor: _pink,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to remove item.')));
    }
  }

  // --------------------------------------------------
  // OPEN WISH REEL
  // --------------------------------------------------

  void _openWishReel(WishListItem item) {
    // HomeScreen receives the original post ID.
    widget.onOpenReel?.call(item.id);
  }

  // --------------------------------------------------
  // STATS
  // --------------------------------------------------

  Widget _buildStats() {
    return Row(
      children: [
        Expanded(child: _statItem(_myVideos.length.toString(), 'REELS')),
        Expanded(child: _statItem(_totalLikes.toString(), 'LIKES')),
        Expanded(child: _statItem(_wishItems.length.toString(), 'WISH LIST')),
      ],
    );
  }

  Widget _statItem(String count, String label) {
    return Column(
      children: [
        Text(
          count,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: const TextStyle(
            color: _muted,
            fontSize: 10,
            letterSpacing: 1,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // PROFILE HEADER
  // --------------------------------------------------

  Widget _buildProfileHeader() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'My Profile',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            IconButton(
              onPressed: () {
                setState(() {
                  _showSettings = !_showSettings;
                });

                _openEditProfile();
              },
              icon: const Icon(Icons.settings_outlined, color: Colors.white70),
            ),
          ],
        ),

        const SizedBox(height: 22),

        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFFE85B8B), Color(0xFFFF9DBB)],
                ),
              ),
              child: CircleAvatar(
                radius: 48,
                backgroundColor: _cardColor,
                backgroundImage: _profileImageBytes != null
                    ? MemoryImage(_profileImageBytes!)
                    : null,
                child: _profileImageBytes == null
                    ? const Icon(Icons.person, color: Colors.white70, size: 48)
                    : null,
              ),
            ),

            InkWell(
              onTap: _pickProfileImage,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: const BoxDecoration(
                  color: _pink,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt,
                  color: Colors.white,
                  size: 17,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        Text(
          _profileName.isEmpty ? 'Your Name' : _profileName,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 7),

        Text(
          _profileBio.isEmpty ? 'Add something about yourself' : _profileBio,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 13,
            height: 1.4,
          ),
        ),

        const SizedBox(height: 15),

        OutlinedButton.icon(
          onPressed: _openEditProfile,
          icon: const Icon(Icons.edit_outlined, size: 16),
          label: const Text('Edit Profile'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _pink,
            side: const BorderSide(color: _pink),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),

        const SizedBox(height: 25),

        _buildStats(),
      ],
    );
  }

  // --------------------------------------------------
  // TABS
  // --------------------------------------------------

  Widget _buildTabs() {
    return Row(
      children: [_tabButton('My Reels', 0), _tabButton('Wish List', 1)],
    );
  }

  Widget _tabButton(String title, int index) {
    final selected = _selectedTab == index;

    return Expanded(
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedTab = index;
          });
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: selected ? _pink : Colors.white12,
                width: selected ? 2 : 1,
              ),
            ),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: selected ? _pink : Colors.white54,
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // MY REELS
  // --------------------------------------------------

  Widget _buildMyVideos() {
    if (_myVideos.isEmpty) {
      return _emptyState(
        icon: Icons.video_library_outlined,
        title: 'No Reels Yet',
        subtitle: 'Your uploaded videos will appear here.',
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 15),
      itemCount: _myVideos.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 0.75,
      ),
      itemBuilder: (context, index) {
        final video = _myVideos[index];

        return Container(
          decoration: BoxDecoration(
            color: _cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white10),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Center(
                child: Icon(
                  Icons.play_circle_outline,
                  color: Colors.white70,
                  size: 38,
                ),
              ),

              Positioned(
                left: 7,
                right: 7,
                bottom: 7,
                child: Text(
                  video.title.isEmpty ? 'My Reel' : video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --------------------------------------------------
  // WISH LIST
  // --------------------------------------------------

  Widget _buildWishList() {
    if (_wishItems.isEmpty) {
      return _emptyState(
        icon: Icons.favorite_border,
        title: 'Your Wish List is Empty',
        subtitle: 'Recreate a reel to save it here.',
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 15),
      itemCount: _wishItems.length,
      itemBuilder: (context, index) {
        return _wishCard(_wishItems[index]);
      },
    );
  }

  Widget _wishCard(WishListItem item) {
    return InkWell(
      onTap: () => _openWishReel(item),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        margin: const EdgeInsets.only(bottom: 13),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cardColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white10),
        ),
        child: Row(
          children: [
            Container(
              width: 68,
              height: 82,
              decoration: BoxDecoration(
                color: const Color(0xFF292929),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.play_circle_outline,
                color: _pink,
                size: 32,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '@${item.creatorName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _pink,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),

                  const SizedBox(height: 7),

                  Text(
                    item.caption.isEmpty ? 'Saved reel' : item.caption,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Row(
                    children: [
                      Icon(
                        Icons.touch_app_outlined,
                        color: Colors.white38,
                        size: 14,
                      ),
                      SizedBox(width: 5),
                      Text(
                        'Tap to watch reel',
                        style: TextStyle(color: Colors.white38, fontSize: 10),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(width: 7),

            IconButton(
              tooltip: 'Mark as done',
              onPressed: () => _markWishDone(item.id),
              icon: const Icon(
                Icons.check_circle_outline,
                color: _pink,
                size: 25,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // EMPTY STATE
  // --------------------------------------------------

  Widget _emptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 55),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white30, size: 55),

          const SizedBox(height: 15),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------
  // SETTINGS
  // --------------------------------------------------

  Widget _buildSettings() {
    return Container(
      margin: const EdgeInsets.only(top: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Settings',
            style: TextStyle(
              color: Colors.white,
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 14),

          _settingTile(Icons.edit_outlined, 'Edit Profile', _openEditProfile),

          _settingTile(
            Icons.photo_camera_outlined,
            'Change Profile Picture',
            _pickProfileImage,
          ),

          _settingTile(Icons.refresh, 'Refresh Profile', _refreshProfile),
        ],
      ),
    );
  }

  Widget _settingTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: _pink),
      title: Text(
        title,
        style: const TextStyle(color: Colors.white70, fontSize: 13),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        color: Colors.white30,
        size: 15,
      ),
      onTap: onTap,
    );
  }

  // --------------------------------------------------
  // BUILD
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,

      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator(color: _pink))
            : RefreshIndicator(
                color: _pink,
                backgroundColor: _cardColor,
                onRefresh: _refreshProfile,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildProfileHeader(),

                      const SizedBox(height: 28),

                      _buildTabs(),

                      if (_selectedTab == 0)
                        _buildMyVideos()
                      else
                        _buildWishList(),

                      if (_showSettings) _buildSettings(),
                    ],
                  ),
                ),
              ),
      ),

      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  // --------------------------------------------------
  // BOTTOM NAVIGATION
  // --------------------------------------------------

  Widget _buildBottomNavigation() {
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
              _bottomItem(
                Icons.home_filled,
                'Home',
                false,
                widget.onHomeTap ?? () => Navigator.pop(context),
              ),

              _bottomItem(
                Icons.add_box_outlined,
                'Upload',
                false,
                widget.onUploadTap ?? () {},
              ),

              _bottomItem(Icons.person, 'Profile', true, () {}),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomItem(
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
            Icon(icon, color: selected ? _pink : Colors.white60, size: 25),

            const SizedBox(height: 4),

            Text(
              label,
              style: TextStyle(
                color: selected ? _pink : Colors.white60,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
