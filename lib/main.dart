import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'screens/splash_screen.dart';
import './screens/local_post_repositary.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize local database
  await Hive.initFlutter();

  // Open application data boxes
  await Hive.openBox<Map>('posts');
  await Hive.openBox<Map>('wishes');
  await Hive.openBox('profile');
  await LocalPostRepository.init();

  runApp(const MyMateApp());
}

class MyMateApp extends StatelessWidget {
  const MyMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'My Mate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        fontFamily: 'Poppins',
      ),
      home: const SplashScreen(),
    );
  }
}
