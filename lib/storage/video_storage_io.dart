import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<Directory> _videoDirectory() async {
  final appDir = await getApplicationDocumentsDirectory();

  final directory = Directory('${appDir.path}/my_mate_videos');

  if (!await directory.exists()) {
    await directory.create(recursive: true);
  }

  return directory;
}

Future<void> init() async {
  await _videoDirectory();
}

Future<void> save(String id, List<int> bytes) async {
  final directory = await _videoDirectory();

  final file = File('${directory.path}/$id.video');

  await file.writeAsBytes(bytes, flush: true);
}

Future<List<int>?> read(String id) async {
  final directory = await _videoDirectory();

  final file = File('${directory.path}/$id.video');

  if (!await file.exists()) return null;

  return file.readAsBytes();
}

Future<void> delete(String id) async {
  final directory = await _videoDirectory();

  final file = File('${directory.path}/$id.video');

  if (await file.exists()) {
    await file.delete();
  }
}
