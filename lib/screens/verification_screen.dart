import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:my_mate/screens/home_screen.dart';

class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final Random _random = Random();

  final List<String> _correctSequence = ['red', 'red', 'pink', 'black'];

  final List<_HeartData> _allHearts = [
    _HeartData(id: 'red1', emoji: '❤️', code: 'red'),
    _HeartData(id: 'red2', emoji: '❤️', code: 'red'),
    _HeartData(id: 'pink', emoji: '💗', code: 'pink'),
    _HeartData(id: 'black', emoji: '🖤', code: 'black'),
    _HeartData(id: 'blue', emoji: '💙', code: 'blue'),
    _HeartData(id: 'purple', emoji: '💜', code: 'purple'),
  ];

  late List<_HeartData> _shuffledHearts;

  final List<String> _selectedCodes = [];
  final TextEditingController _controller = TextEditingController();

  bool _isLocked = false;
  bool _isSuccess = false;

  String _message = 'Select the correct hearts to unlock';

  @override
  void initState() {
    super.initState();
    _shuffleHearts();
  }

  void _shuffleHearts() {
    _shuffledHearts = List.from(_allHearts)..shuffle(_random);
  }

  void _selectHeart(_HeartData heart) {
    if (_isLocked || _isSuccess) return;

    final int index = _selectedCodes.length;

    if (index >= _correctSequence.length) return;

    if (heart.code == _correctSequence[index]) {
      setState(() {
        _selectedCodes.add(heart.code);
        _controller.text = _selectedCodes
            .map((code) => _heartEmoji(code))
            .join('  ');

        _message = 'Correct! Keep going...';
      });

      if (_selectedCodes.length == _correctSequence.length) {
        _unlock();
      }
    } else {
      _wrongSelection();
    }
  }

  String _heartEmoji(String code) {
    switch (code) {
      case 'red':
        return '❤️';
      case 'pink':
        return '💗';
      case 'black':
        return '🖤';
      default:
        return '';
    }
  }

  void _wrongSelection() {
    setState(() {
      _isLocked = true;
      _message = 'Wrong combination! Try again.';
    });

    Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;

      setState(() {
        _selectedCodes.clear();
        _controller.clear();
        _shuffleHearts();
        _isLocked = false;
        _message = 'Select the correct hearts to unlock';
      });
    });
  }

  void _unlock() {
    setState(() {
      _isSuccess = true;
      _message = 'Verification Successful!';
    });

    Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, animation, secondaryAnimation) => const HomeScreen(),
          transitionsBuilder: (_, animation, secondaryAnimation, child) {
            return FadeTransition(opacity: animation, child: child);
          },
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080808),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: Colors.white,
                    size: 42,
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'MY MATE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                    ),
                  ),

                  const SizedBox(height: 10),

                  const Text(
                    'A little secret between two hearts',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),

                  const SizedBox(height: 42),

                  const Text(
                    'Heart Verification',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.w600,
                    ),
                  ),

                  const SizedBox(height: 10),

                  Text(
                    'Choose the correct heart combination',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.5),
                      fontSize: 13,
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Selected hearts text field
                  TextField(
                    controller: _controller,
                    readOnly: true,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      letterSpacing: 5,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Your heart sequence',
                      hintStyle: const TextStyle(
                        color: Colors.white30,
                        fontSize: 14,
                        letterSpacing: 0,
                      ),
                      filled: true,
                      fillColor: const Color(0xFF171717),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 18,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Six shuffled heart buttons
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _shuffledHearts.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 16,
                          mainAxisSpacing: 16,
                          childAspectRatio: 1.35,
                        ),
                    itemBuilder: (context, index) {
                      final heart = _shuffledHearts[index];

                      return _HeartButton(
                        heart: heart,
                        onTap: () => _selectHeart(heart),
                        disabled: _isLocked || _isSuccess,
                      );
                    },
                  ),

                  const SizedBox(height: 28),

                  // Progress indicators
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (index) {
                      final bool completed = index < _selectedCodes.length;

                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        width: completed ? 24 : 9,
                        height: 9,
                        decoration: BoxDecoration(
                          color: completed
                              ? const Color(0xFFE84B70)
                              : Colors.white24,
                          borderRadius: BorderRadius.circular(20),
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 22),

                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Text(
                      _message,
                      key: ValueKey(_message),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _isSuccess
                            ? Colors.greenAccent
                            : _isLocked
                            ? Colors.redAccent
                            : Colors.white60,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeartData {
  final String id;
  final String emoji;
  final String code;

  const _HeartData({required this.id, required this.emoji, required this.code});
}

class _HeartButton extends StatelessWidget {
  final _HeartData heart;
  final VoidCallback onTap;
  final bool disabled;

  const _HeartButton({
    required this.heart,
    required this.onTap,
    required this.disabled,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF191919),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: disabled ? null : onTap,
        borderRadius: BorderRadius.circular(18),
        child: Center(
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 150),
            opacity: disabled ? 0.45 : 1,
            child: Text(heart.emoji, style: const TextStyle(fontSize: 35)),
          ),
        ),
      ),
    );
  }
}
